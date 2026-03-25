-- ============================================================
-- SUPABASE MIGRATION: Delivery Partner OTP Confirmation
-- Run this in the Supabase SQL Editor (one time only)
-- ============================================================
-- Adds two columns to the orders table:
--   delivery_otp             - 6-digit OTP generated at dispatch time
--   delivery_otp_generated_at- Timestamp when the OTP was generated (for expiry)
-- ============================================================

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS delivery_otp TEXT,
  ADD COLUMN IF NOT EXISTS delivery_otp_generated_at TIMESTAMPTZ;

-- Optional: index for faster lookup when delivery partner confirms
CREATE INDEX IF NOT EXISTS idx_orders_delivery_otp
  ON orders (delivery_otp)
  WHERE delivery_otp IS NOT NULL;

-- Verify columns were added (should return 0 rows with an error otherwise)
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'orders'
  AND column_name IN ('delivery_otp', 'delivery_otp_generated_at');
