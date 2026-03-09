-- ============================================================
-- Add Refund Tracking to Existing Migration
-- ============================================================
-- Run this AFTER the main migration if refund columns don't exist

-- Add refund tracking columns (if not already added)
ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS refund_status TEXT CHECK (refund_status IN ('none', 'pending', 'completed', 'failed'));

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS refund_initiated_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS refund_completed_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS refund_reference TEXT;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS refund_reason TEXT;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS cancelled_by TEXT;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS cancelled_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE orders
  ADD COLUMN IF NOT EXISTS cancellation_reason TEXT;

-- Update payment_status constraint to include 'refunded'
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_payment_status_check;

ALTER TABLE orders
  ADD CONSTRAINT orders_payment_status_check 
  CHECK (payment_status IN ('pending', 'completed', 'failed', 'refunded'));

-- Set default refund_status for existing orders
UPDATE orders 
SET refund_status = 'none'
WHERE refund_status IS NULL;

-- Create index for refund queries
CREATE INDEX IF NOT EXISTS idx_orders_refund_status ON orders(refund_status);

-- Add comments
COMMENT ON COLUMN orders.refund_status IS 'Refund status: none (default) | pending (initiated) | completed | failed';
COMMENT ON COLUMN orders.refund_initiated_at IS 'When refund process started';
COMMENT ON COLUMN orders.refund_completed_at IS 'When refund was successfully processed';
COMMENT ON COLUMN orders.refund_reference IS 'Payment gateway refund transaction ID';
COMMENT ON COLUMN orders.refund_reason IS 'Why refund was issued (e.g., admin rejection after payment)';
COMMENT ON COLUMN orders.cancelled_by IS 'Name/UID of person who cancelled the order';
COMMENT ON COLUMN orders.cancelled_at IS 'When order was cancelled';
COMMENT ON COLUMN orders.cancellation_reason IS 'Detailed reason for cancellation';

-- Verification query
SELECT 
  column_name, 
  data_type,
  is_nullable
FROM information_schema.columns
WHERE table_name = 'orders'
  AND column_name IN (
    'refund_status', 
    'refund_initiated_at', 
    'refund_completed_at',
    'refund_reference',
    'refund_reason',
    'cancelled_by',
    'cancelled_at',
    'cancellation_reason'
  )
ORDER BY column_name;

-- Test refund flow query
SELECT 
  id,
  status,
  payment_status,
  refund_status,
  refund_reason,
  cancelled_by,
  cancellation_reason
FROM orders
WHERE status = 'cancelled'
  AND refund_status IS NOT NULL
LIMIT 5;
