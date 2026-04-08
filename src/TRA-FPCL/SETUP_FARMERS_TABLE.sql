-- ============================================================
-- FARMERS TABLE SETUP - Run this in Supabase SQL Editor
-- ============================================================
-- This script ensures the farmers table exists and has realtime enabled
-- Run this if your farmer stats are not updating in the app

-- Drop existing table if you want to start fresh (CAUTION: deletes all data)
-- DROP TABLE IF EXISTS farmers CASCADE;

-- Create farmers table with multi-crop support
CREATE TABLE IF NOT EXISTS farmers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  rae_uid TEXT NOT NULL REFERENCES profiles(uid) ON DELETE CASCADE,
  name TEXT NOT NULL,
  village TEXT NOT NULL DEFAULT '',
  phone TEXT NOT NULL DEFAULT '',
  crops JSONB NOT NULL DEFAULT '[]'::jsonb,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- If upgrading from old schema, add crops column if it doesn't exist
DO $$ 
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'farmers' AND column_name = 'crops'
  ) THEN
    ALTER TABLE farmers ADD COLUMN crops JSONB NOT NULL DEFAULT '[]'::jsonb;
  END IF;
END $$;

-- ============================================================
-- MIGRATION: Convert old single crop data to new format
-- ============================================================
-- Run this ONLY if you have existing data with crop_type/land_area columns
-- This converts old data: crop_type='Cotton', land_area=5.0
-- To new format: crops=[{"crop_name": "Cotton", "season": "", "land_area": 5.0}]

DO $$ 
BEGIN
  -- Check if old columns exist
  IF EXISTS (
    SELECT 1 FROM information_schema.columns 
    WHERE table_name = 'farmers' AND column_name = 'crop_type'
  ) THEN
    -- Migrate data from old columns to new JSONB array
    UPDATE farmers
    SET crops = jsonb_build_array(
      jsonb_build_object(
        'crop_name', COALESCE(crop_type, ''),
        'crop_type', COALESCE(crop_type, ''),
        'season', '',
        'land_area', COALESCE(land_area, 0)
      )
    )
    WHERE crops = '[]'::jsonb OR crops IS NULL;
    
    -- Optional: Remove old columns after successful migration
    -- Uncomment these lines after verifying migration worked correctly
    -- ALTER TABLE farmers DROP COLUMN IF EXISTS crop_type;
    -- ALTER TABLE farmers DROP COLUMN IF EXISTS land_area;
    
    RAISE NOTICE 'Migration completed. Old crop data converted to new format.';
  END IF;
END $$;

-- Create indexes for performance
CREATE INDEX IF NOT EXISTS idx_farmers_rae_uid ON farmers(rae_uid);
CREATE INDEX IF NOT EXISTS idx_farmers_village ON farmers(village);
CREATE INDEX IF NOT EXISTS idx_farmers_created_at ON farmers(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_farmers_crops_gin ON farmers USING gin(crops);

-- Disable RLS (since we're filtering by RAE UID in the app)
ALTER TABLE farmers DISABLE ROW LEVEL SECURITY;

-- IMPORTANT: Enable realtime for the farmers table
-- This makes the stats update automatically when farmers are added
DO $$ 
BEGIN
  -- Add table to realtime publication if not already added
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables 
    WHERE pubname = 'supabase_realtime' 
    AND tablename = 'farmers'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE farmers;
  END IF;
END $$;

-- Verify realtime is enabled
SELECT schemaname, tablename 
FROM pg_publication_tables 
WHERE pubname = 'supabase_realtime' 
AND tablename = 'farmers';

-- Check if table was created successfully
SELECT 
  table_name, 
  column_name, 
  data_type 
FROM information_schema.columns 
WHERE table_name = 'farmers'
ORDER BY ordinal_position;

-- Show current farmer count
SELECT 
  COUNT(*) as total_farmers,
  COUNT(DISTINCT rae_uid) as total_raes,
  COUNT(DISTINCT village) as total_villages,
  COALESCE(
    (
      SELECT SUM((crop_item->>'land_area')::numeric)
      FROM farmers f2,
           LATERAL jsonb_array_elements(f2.crops) AS crop_item
    ),
    0
  ) as total_acres
FROM farmers;
