-- Migration: Add RAE Onboarding by SME
-- Run this in Supabase SQL Editor

-- Add onboarded_by column to profiles table
-- This tracks which SME onboarded/pre-registered this RAE
ALTER TABLE profiles ADD COLUMN IF NOT EXISTS onboarded_by TEXT REFERENCES profiles(uid) ON DELETE SET NULL;

-- Index for faster lookups of RAEs onboarded by a specific SME
CREATE INDEX IF NOT EXISTS idx_profiles_onboarded_by ON profiles(onboarded_by);
