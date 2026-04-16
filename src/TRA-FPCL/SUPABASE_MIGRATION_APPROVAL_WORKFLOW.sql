-- ============================================================
-- Migration: Multi-Stage Approval Workflow
-- ============================================================
-- Flow: RAE → SME → Payment → Admin → Supplier → Dispatch
-- Run this in Supabase SQL Editor

-- 1. Add new columns to orders table
ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS sme_approved_by TEXT,
  ADD COLUMN IF NOT EXISTS sme_approved_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS payment_status TEXT DEFAULT 'pending' CHECK (payment_status IN ('pending', 'completed', 'failed', 'refunded')),
  ADD COLUMN IF NOT EXISTS payment_completed_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS payment_reference TEXT,
  ADD COLUMN IF NOT EXISTS payment_receipt_url TEXT,
  ADD COLUMN IF NOT EXISTS admin_approved_by TEXT,
  ADD COLUMN IF NOT EXISTS admin_approved_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS supplier_approved_by TEXT,
  ADD COLUMN IF NOT EXISTS supplier_approved_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS dispatched_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS refund_status TEXT CHECK (refund_status IN ('none', 'pending', 'completed', 'failed')),
  ADD COLUMN IF NOT EXISTS refund_initiated_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS refund_completed_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS refund_reference TEXT,
  ADD COLUMN IF NOT EXISTS refund_reason TEXT,
  ADD COLUMN IF NOT EXISTS cancelled_by TEXT,
  ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMP WITH TIME ZONE,
  ADD COLUMN IF NOT EXISTS cancellation_reason TEXT;

-- 2. Migrate existing data BEFORE applying new status constraint
-- Convert legacy statuses to new workflow stages so constraint creation succeeds.
UPDATE orders
SET status = 'admin_approved'
WHERE status = 'confirmed';

UPDATE orders
SET status = 'dispatched'
WHERE status = 'shipped';

-- 3. Update status check constraint to include new statuses
-- Drop old constraint
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;

-- Add new constraint with all stages
ALTER TABLE orders
  ADD CONSTRAINT orders_status_check
  CHECK (status IN (
    'pending',           -- Initial state after RAE places order
    'sme_approved',      -- After SME approves
    'payment_completed', -- After payment is done
    'admin_approved',    -- After FPCL Admin approves
    'supplier_approved', -- After Supplier approves
    'dispatched',        -- After dispatch
    'shipped',           -- Backward compatibility with legacy orders
    'delivered',         -- Final delivery
    'cancelled'          -- Cancelled at any stage
  ));

-- Set default payment status for existing orders
UPDATE orders 
SET payment_status = 'completed'
WHERE status IN ('admin_approved', 'supplier_approved', 'dispatched', 'delivered');

-- 4. Create indexes for better query performance
CREATE INDEX IF NOT EXISTS idx_orders_sme_uid ON orders(sme_uid);
CREATE INDEX IF NOT EXISTS idx_orders_payment_status ON orders(payment_status);
CREATE INDEX IF NOT EXISTS idx_orders_supplier_uid ON orders(supplier_uid);

-- 5. Add comments for documentation
COMMENT ON COLUMN orders.sme_approved_by IS 'SME/District Advisor who approved the order';
COMMENT ON COLUMN orders.sme_approved_at IS 'Timestamp when SME approved';
COMMENT ON COLUMN orders.payment_status IS 'Payment status: pending/completed/failed/refunded';
COMMENT ON COLUMN orders.payment_completed_at IS 'Timestamp when payment was completed';
COMMENT ON COLUMN orders.payment_reference IS 'Payment transaction reference ID';
COMMENT ON COLUMN orders.payment_receipt_url IS 'Public URL to uploaded payment receipt image';
COMMENT ON COLUMN orders.admin_approved_by IS 'FPCL Admin who approved the order';
COMMENT ON COLUMN orders.admin_approved_at IS 'Timestamp when Admin approved';
COMMENT ON COLUMN orders.supplier_approved_by IS 'Supplier who approved the order';
COMMENT ON COLUMN orders.supplier_approved_at IS 'Timestamp when Supplier approved';
COMMENT ON COLUMN orders.dispatched_at IS 'Timestamp when order was dispatched';
COMMENT ON COLUMN orders.refund_status IS 'Refund status: none/pending/completed/failed';
COMMENT ON COLUMN orders.refund_initiated_at IS 'Timestamp when refund was initiated';
COMMENT ON COLUMN orders.refund_completed_at IS 'Timestamp when refund was completed';
COMMENT ON COLUMN orders.refund_reference IS 'Refund transaction reference ID';
COMMENT ON COLUMN orders.refund_reason IS 'Reason for refund (admin rejection, etc.)';
COMMENT ON COLUMN orders.cancelled_by IS 'User who cancelled the order';
COMMENT ON COLUMN orders.cancelled_at IS 'Timestamp when order was cancelled';
COMMENT ON COLUMN orders.cancellation_reason IS 'Reason for order cancellation';

-- 6. Create view for order workflow tracking
CREATE OR REPLACE VIEW order_workflow_status AS
SELECT 
  o.id,
  o.rae_uid,
  o.status,
  o.created_at,
  o.sme_approved_by,
  o.sme_approved_at,
  o.payment_status,
  o.payment_completed_at,
  o.admin_approved_by,
  o.admin_approved_at,
  o.supplier_approved_by,
  o.supplier_approved_at,
  o.dispatched_at,
  p.name as rae_name,
  p.district as rae_district,
  sme.name as sme_name,
  admin.name as admin_name,
  supplier.name as supplier_name,
  o.payment_receipt_url
FROM orders o
LEFT JOIN profiles p ON o.rae_uid = p.uid
LEFT JOIN profiles sme ON o.sme_uid = sme.uid
LEFT JOIN profiles admin ON o.admin_approved_by = admin.uid
LEFT JOIN profiles supplier ON o.supplier_uid = supplier.uid;

-- 7. Enable realtime for orders table (if not already enabled)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime' AND tablename = 'orders'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE orders;
  END IF;
END$$;

-- 8. Storage bucket and policies for payment receipt uploads
INSERT INTO storage.buckets (id, name, public)
VALUES ('payment-receipts', 'payment-receipts', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND policyname = 'Authenticated upload payment receipts'
  ) THEN
    CREATE POLICY "Authenticated upload payment receipts"
      ON storage.objects
      FOR INSERT
      TO authenticated
      WITH CHECK (bucket_id = 'payment-receipts');
  END IF;
END
$$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND policyname = 'Anonymous upload payment receipts'
  ) THEN
    CREATE POLICY "Anonymous upload payment receipts"
      ON storage.objects
      FOR INSERT
      TO anon
      WITH CHECK (bucket_id = 'payment-receipts');
  END IF;
END
$$;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE schemaname = 'storage'
      AND tablename = 'objects'
      AND policyname = 'Public read payment receipts'
  ) THEN
    CREATE POLICY "Public read payment receipts"
      ON storage.objects
      FOR SELECT
      USING (bucket_id = 'payment-receipts');
  END IF;
END
$$;

NOTIFY pgrst, 'reload schema';

NOTIFY pgrst, 'reload schema';

-- ============================================================
-- Verification Queries
-- ============================================================

-- Check if columns were added successfully
SELECT column_name, data_type, is_nullable
FROM information_schema.columns
WHERE table_name = 'orders'
AND column_name IN ('sme_approved_by', 'payment_status', 'payment_receipt_url', 'admin_approved_by', 'supplier_approved_by');

-- Check status values distribution
SELECT status, COUNT(*) as count
FROM orders
GROUP BY status
ORDER BY count DESC;

COMMENT ON TABLE orders IS 'Orders table with multi-stage approval workflow: RAE → SME → Payment → Admin → Supplier → Dispatch';
