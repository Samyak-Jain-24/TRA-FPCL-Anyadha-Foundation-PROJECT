-- ============================================================
-- SUPABASE MIGRATION: Delivery Partner Portal Assignment Support
-- Run this in Supabase SQL Editor (one time only)
-- ============================================================
-- Adds structured assignment support so each dispatched order is scoped
-- to a specific delivery partner account.
--
-- New column:
--   delivery_partner_uid TEXT REFERENCES profiles(uid)
-- ============================================================

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS delivery_partner_uid TEXT REFERENCES profiles(uid) ON DELETE SET NULL;

-- Query optimization for dashboard lists (pending + delivered history)
CREATE INDEX IF NOT EXISTS idx_orders_delivery_partner_uid
  ON orders (delivery_partner_uid);

CREATE INDEX IF NOT EXISTS idx_orders_delivery_partner_status
  ON orders (delivery_partner_uid, status);

-- Verify column exists
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'orders'
  AND column_name IN ('delivery_partner_uid');
