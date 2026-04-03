-- ============================================================
-- SUPABASE MIGRATION: Delivery Tracking Sessions
-- ============================================================
-- NOTE:
-- This project stores app users in public.profiles (Firebase UID as TEXT).
-- delivery_partner_id therefore references profiles(uid).
-- ============================================================

CREATE TABLE IF NOT EXISTS delivery_tracking_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  delivery_partner_id TEXT NOT NULL REFERENCES profiles(uid) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'created'
    CHECK (status IN ('created', 'in_transit', 'completed')),
  last_lat FLOAT8,
  last_lng FLOAT8,
  last_updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_delivery_tracking_sessions_order_id
  ON delivery_tracking_sessions(order_id);

CREATE INDEX IF NOT EXISTS idx_delivery_tracking_sessions_partner_id
  ON delivery_tracking_sessions(delivery_partner_id);

CREATE INDEX IF NOT EXISTS idx_delivery_tracking_sessions_status
  ON delivery_tracking_sessions(status);

-- Enable Supabase Realtime publication for this table.
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE delivery_tracking_sessions;
EXCEPTION
  WHEN duplicate_object THEN
    NULL;
END $$;
