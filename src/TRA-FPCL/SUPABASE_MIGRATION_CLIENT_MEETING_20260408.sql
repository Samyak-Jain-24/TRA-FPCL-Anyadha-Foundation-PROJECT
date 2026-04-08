-- ============================================================
-- Client Meeting Updates - 08-04-2026
-- ============================================================
-- Run this in Supabase SQL Editor and then run:
--   NOTIFY pgrst, 'reload schema';

-- Add location fields used in SME -> RAE onboarding.
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS village TEXT NOT NULL DEFAULT '',
  ADD COLUMN IF NOT EXISTS mandal TEXT NOT NULL DEFAULT '';

-- Ensure admin/SME onboarding ownership is tracked.
ALTER TABLE profiles
  ADD COLUMN IF NOT EXISTS onboarded_by TEXT REFERENCES profiles(uid) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_profiles_onboarded_by ON profiles(onboarded_by);
CREATE INDEX IF NOT EXISTS idx_profiles_role ON profiles(role);
CREATE INDEX IF NOT EXISTS idx_profiles_phone ON profiles(phone);
