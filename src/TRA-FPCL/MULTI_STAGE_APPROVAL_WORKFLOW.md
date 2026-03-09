# Multi-Stage Order Approval Workflow - Implementation Guide

##  Order Workflow Stages

```
RAE Places Order
       ↓
[1] SME Approval (District Advisor) → status: 'pending' → 'sme_approved'
       ↓
[2] Payment Completion → status: 'sme_approved' → 'payment_completed'
       ↓
[3] Admin Approval (FPCL Admin) → status: 'payment_completed' → 'admin_approved'
       ↓
[4] Supplier Approval → status: 'admin_approved' → 'supplier_approved'
       ↓
[5] Dispatch → status: 'supplier_approved' → 'dispatched'
       ↓
[6] Delivery → status: 'dispatched' → 'delivered'
```

## 🚀 Setup Instructions

### 1. Run Database Migration (REQUIRED)
```bash
File: SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql
```
Run this in Supabase SQL Editor to:
- Add new columns for approval tracking
- Update status constraints
- Migrate existing data
- Create indexes

### 2. Files Modified/Created

#### Created Files:
1. **SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql**
   - Database schema updates
   - New columns: sme_approved_by, payment_status, admin_approved_by, supplier_approved_by,etc.
   - Updated status enum values

2. **lib/screens/sme/sme_order_approval_screen.dart**
   - SME order approval interface
   - Shows pending orders from district
   - Approve/reject functionality

#### Modified Files:
1. **lib/services/admin_service.dart**
   - Updated OrderSummary model with all approval stages
   - Added methods: approveBySme, markPaymentCompleted, approveByAdmin, approveBySupplier, markDispatched
   - Updated _enrichOrders to extract new fields

2. **lib/services/sme_service.dart**
   - Added getPendingOrdersForDistrict()
   - Added approveOrder() for SME stage
   - Added rejectOrder()

3. **lib/screens/dashboard/sme_dashboard.dart**
   - Added _buildPendingOrdersSection()
   - Shows orange card with pending order count
   - Links to SmeOrderApprovalScreen

4. **lib/screens/admin/order_approval_screen.dart**
   - Updated to show 4 tabs: Payment Done, Admin Approved, Supplier OK, Dispatched
   - Changed from 3-tab to 4-tab layout
   - Updated approval handlers

## 📋 Order Status Values

| Status | Description | Who Can See | Who Can Act |
|--------|-------------|-------------|-------------|
| `pending` | RAE placed order | SME (District) | SME approves |
| `sme_approved` | SME approved | Admin (for payment) | Mark payment done |
| `payment_completed` | Payment received | FPCL Admin | Admin approves |
| `admin_approved` | Admin approved | Supplier | Supplier approves |
| `supplier_approved` | Supplier ready | Admin/Supplier | Mark dispatched |
| `dispatched` | Order shipped | RAE/Admin | Mark delivered |
| `delivered` | Order completed | All | View only |
| `cancelled` | Order cancelled | All | View only |

## 🔑 Database Schema Changes

### New Columns Added to `orders` Table:
```sql
- sme_uid TEXT
- sme_approved_by TEXT
- sme_approved_at TIMESTAMP
- payment_status TEXT ('pending'|'completed'|'failed')
- payment_completed_at TIMESTAMP
- payment_reference TEXT
- admin_approved_by TEXT
- admin_approved_at TIMESTAMP
- supplier_approved_by TEXT
- supplier_approved_at TIMESTAMP
- dispatched_at TIMESTAMP
```

## 🎯 User Flows

### RAE Places Order:
1. RAE adds items to cart
2. RAE submits order
3. Order status: `pending`
4. RAE can track order status in Track Orders screen

### SME Approves (Stage 1):
1. SME logs into dashboard
2. Sees "Orders Pending Approval" orange card
3. Taps to open SME Order Approval screen
4. Reviews order details (amount, items, RAE info)
5. Taps "Approve Order" → status changes to `sme_approved`
6. Or taps "Reject" → status changes to `cancelled`

### Payment Completion (Stage 2):
1. After SME approval, payment is processed
2. Admin marks payment as completed with reference number
3. Status changes to `payment_completed`

### Admin Approves (Stage 3):
1. FPCL Admin sees "Payment Done" tab in Order Approval screen
2. Reviews orders with payment completed
3. Taps "Approve" → status changes to `admin_approved`

### Supplier Approves (Stage 4):
1. Supplier sees "Admin Approved" orders
2. Confirms ability to fulfill order
3. Taps "Approve" → status changes to `supplier_approved`

### Dispatch (Stage 5):
1. Supplier/Admin marks order as dispatched
2. Status changes to `dispatched`
3. Tracking information added

### Delivery (Stage 6):
1. Order delivered to RAE
2. Status changes to `delivered`
3. Order workflow complete

## 🧪 Testing Steps

### Test Stage 1: SME Approval
1. Login as RAE → Place an order
2. Login as SME (same district as RAE)
3. Dashboard should show "Orders Pending Approval" card
4. Tap card → See pending order
5. Tap "Approve Order" → Confirm approval
6. Order status → `sme_approved`

### Test Stage 2: Payment
1. Admin marks payment completed
2. Order status → `payment_completed`

### Test Stage 3: Admin Approval
1. Login as Admin
2. Navigate to Order Approval screen
3. See "Payment Done" tab with order
4. Tap "Approve" → Confirm
5. Order status → `admin_approved`

### Test Stage 4: Supplier Approval
1. Login as Supplier
2. See pending approvals
3. Approve order
4. Order status → `supplier_approved`

### Test Stage 5: Dispatch & Delivery
1. Mark order as dispatched
2. Mark as delivered
3. Complete workflow

## 📊 Admin Service Methods

### Approval Methods:
```dart
// Stage 1: SME approves
await AdminService().approveBySme(orderId, smeUid, smeName);

// Stage 2: Payment completed
await AdminService().markPaymentCompleted(orderId, paymentReference);

// Stage 3: Admin approves
await AdminService().approveByAdmin(orderId, adminName);

// Stage 4: Supplier approves
await AdminService().approveBySupplier(orderId, supplierUid, supplierName);

// Stage 5: Dispatch
await AdminService().markDispatched(orderId);

// Stage 6: Deliver
await AdminService().markDelivered(orderId);

// Cancel at any stage
await AdminService().cancelOrder(orderId, reason);
```

### Query Methods:
```dart
// Get orders by status
await AdminService().getAllOrders(status: 'payment_completed');

// Get all pending orders (for SME by district)
await SmeService().getPendingOrdersForDistrict(district);
```

## 🎨 UI Components

### SME Dashboard:
- Orange gradient card showing pending order count
- Tappable to open SME Order Approval Screen
- Hidden when no pending orders

### SME Order Approval Screen:
- Purple header with district name
- Order cards with:
  * Order ID badge
  * RAE name and code
  * District, date, item count
  * Total amount in green
  * Approve (green) / Reject (red) buttons

### Admin Order Approval Screen:
- 4 horizontal tabs (scrollable):
  * Payment Done (pending admin approval)
  * Admin Approved (pending supplier)
  * Supplier OK (pending dispatch)
  * Dispatched
- Each tab shows count
- Cards show workflow progress

## 🐛 Common Issues

### Issue: "No pending orders" in SME dashboard
**Solution**: Ensure RAE and SME are in the same district. Check:
```sql
SELECT p.name, p.district, p.role 
FROM profiles p 
WHERE p.role IN ('RAE', 'SME');
```

### Issue: Order stuck in one stage
**Solution**: Check order status in database:
```sql
SELECT id, status, sme_approved_at, payment_status, admin_approved_at 
FROM orders 
WHERE id = 'order-id-here';
```

### Issue: Migration fails
**Solution**: Drop and recreate constraint:
```sql
ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;
-- Then run the migration again
```

## 📝 Notes

- **Backward Compatibility**: Old `approveOrder()` method is deprecated but still works
- **Payment Status**: Separate from order status for better tracking
- **District Matching**: SME only sees orders from RAEs in their district
- **Realtime Updates**: Orders table has realtime enabled for live status updates
- **Multi-tenancy**: Each role sees only relevant orders based on their stage access

## 🔄 Status Transition Rules

```
pending → sme_approved (SME only)
sme_approved → payment_completed (Admin only)
payment_completed → admin_approved (Admin only)
admin_approved → supplier_approved (Supplier only)
supplier_approved → dispatched (Supplier/Admin)
dispatched → delivered (System/Admin)

Any status → cancelled (Admin/SME/Supplier with reason)
```

## 🚀 Next Steps

### To Complete Full Implementation:

1. ✅ Run database migration
2. ✅ Update AdminService with new methods
3. ✅ Create SME Order Approval Screen
4. ✅ Update SME Dashboard with pending orders card
5. ⚠️ Update Admin Order Approval Screen (partially done)
6. ⏳ Create Supplier Order Approval Screen
7. ⏳ Update RAE Order Tracking to show all stages
8. ⏳ Add payment processing UI
9. ⏳ Add notifications for each approval stage
10. ⏳ Test complete workflow end-to-end

### Recommended Enhancements:
- Email/SMS notifications at each stage
- Order history/audit log
- Bulk approval for SME/Admin
- Export orders by stage
- Analytics dashboard showing stage bottlenecks

---

**Implementation Status**: Core workflow implemented, needs completion of Supplier screens and RAE tracking updates.
