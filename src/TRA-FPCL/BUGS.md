# BUGS & REMAINING TASKS
*Last updated: March 11, 2026*

---

## 🔴 High Priority — FCM Notifications Not Wired

The FCM infrastructure is complete (Cloud Functions written, `NotificationService` and `FCMSenderService` exist, `main.dart` initializes FCM), but the actual notification calls are **missing** in 5 places.

### BUG-001: Chat notifications not sent on message send
**File:** `lib/screens/chat/chat_screen.dart`  
**Problem:** `FCMSenderService.sendChatNotification()` is never called after a message is inserted. The receiver gets no push notification when a new message arrives.  
**Fix:** In `_sendMessage()`, after the Supabase insert, resolve the receiver UID and call `FCMSenderService.sendChatNotification(...)`. See `FCM_CHECKLIST.md` Step 7 for the exact code.

---

### BUG-002: Advisory request notification not sent to district SMEs
**File:** `lib/screens/rae/request_advisory_screen.dart`  
**Problem:** When an RAE submits an advisory request, district SMEs receive no push notification. They only see it if they manually open the dashboard.  
**Fix:** In `_sendRequest()`, after creating the conversation row, call `FCMSenderService.sendAdvisoryRequestNotification(...)`. See `FCM_CHECKLIST.md` Step 8.

---

### BUG-003: Advisory accepted notification not sent to RAE
**File:** `lib/screens/dashboard/sme_dashboard.dart`  
**Problem:** When an SME accepts an advisory request, the RAE gets no push notification. They only find out if they open the app.  
**Fix:** In `_acceptRequest()`, after calling `acceptAdvisoryRequest()`, fetch the SME profile name and call `FCMSenderService.sendAdvisoryAcceptedNotification(...)`. See `FCM_CHECKLIST.md` Step 9.

---

### BUG-004: Order dispatch notification not sent to RAE
**File:** `lib/screens/admin/order_approval_screen.dart` (dispatch action)  
**Problem:** When an admin/supplier marks an order as dispatched, the RAE who placed the order gets no push notification.  
**Fix:** After the dispatch status update, call `FCMSenderService.sendOrderDispatchNotification(raeUid: ..., orderId: ..., productName: ...)`. See `FCM_CHECKLIST.md` Step 10.

---

### BUG-005: FCM token not cleared on logout
**File:** `lib/services/auth_service.dart`  
**Problem:** On sign-out, the stale FCM token remains in Supabase `profiles`. This means a logged-out user could still receive push notifications on a shared device.  
**Fix:** In the sign-out method, call `await NotificationService().clearToken()` before `FirebaseAuth.instance.signOut()`. See `FCM_CHECKLIST.md` Step 11.

---

## 🟠 Medium Priority — Deployment & DB Setup

### BUG-006: Firebase Cloud Functions not deployed
**Files:** `functions/src/index.ts`, `firebase.json`  
**Problem:** The Cloud Functions (`sendChatNotification`, `sendAdvisoryNotification`, `sendAdvisoryAcceptedNotification`, `sendOrderNotification`) are written but not deployed. All FCM sends will fail with a "function not found" error at runtime.  
**Fix:**
1. Ensure Firebase CLI is installed: `npm install -g firebase-tools`
2. Enable **Firebase Cloud Messaging API** in Google Cloud Console for the project
3. Run: `firebase deploy --only functions` from the project root

---

### BUG-007: SUPABASE_MIGRATION_FCM.sql may not have been applied
**File:** `SUPABASE_MIGRATION_FCM.sql`  
**Problem:** The `fcm_token` column needs to exist in the `profiles` table for token storage to work. If the migration hasn't been run, `NotificationService._saveFCMToken()` will silently fail.  
**Fix:** Run `SUPABASE_MIGRATION_FCM.sql` in the Supabase SQL Editor and verify with:
```sql
SELECT fcm_token FROM profiles LIMIT 1;
```

---

### BUG-008: SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql needs to be run
**File:** `SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql`  
**Problem:** The multi-stage approval workflow (SME → Payment → Admin → Supplier → Dispatch) requires new columns on the `orders` table (`sme_uid`, `sme_approved_by`, `sme_approved_at`, `payment_status`, `payment_reference`, `admin_approved_by`, `supplier_approved_by`, `dispatched_at`). Without this migration, any approval action will throw a column-not-found error.  
**Fix:** Run `SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql` in Supabase SQL Editor.

---

## 🟡 Medium Priority — Placeholder / Incomplete UI

### BUG-009: Admin "View Performance" button is a placeholder
**File:** `lib/screens/admin/suppliers_screen.dart` (line ~417)  
**Problem:** The "View Performance" button on each supplier card shows a SnackBar stub (`'Supplier performance metrics coming soon'`). There is no actual supplier performance screen.  
**Status:** Acknowledged in V7_IMPLEMENTATION_SUMMARY.md as a future enhancement.  
**Future fix:** Build a supplier performance screen showing total orders fulfilled, on-time delivery rate, and revenue generated, wired from `AdminService.getSuppliers()`.

---

### BUG-010: RAE Earnings Screen uses hardcoded demo data
**File:** `lib/screens/rae/earnings_screen.dart`  
**Problem:** The screen renders with static/hardcoded commission figures rather than reading actual order data from Supabase. There is no live earnings calculation.  
**Fix:** Replace demo data with a real query: aggregate `total_amount` from `orders` where `rae_uid = currentUser.uid` and `status = 'delivered'`, then apply the commission rate.

---

## 🟢 Low Priority — Polish & Future Enhancements

### ENH-001: Cancelled orders — no cancellation reason displayed
**File:** `lib/screens/rae/track_orders_screen.dart`  
If a cancellation reason is stored in order notes, it is not surfaced in the Cancelled tab UI.

### ENH-002: Chat — missing image/file attachments
**File:** `lib/screens/chat/chat_screen.dart`  
The chat input only supports plain text. File/image attachment support is not implemented.

### ENH-003: Chat — no typing indicators
**File:** `lib/screens/chat/chat_screen.dart`  
No typing indicator is shown when the other party is composing a message.

### ENH-004: Chat — no message search or archiving
**File:** `lib/screens/chat/chat_screen.dart`  
Searching through chat history and archiving/deleting conversations are not implemented.

### ENH-005: Suppliers screen — no offline cache
**File:** `lib/screens/admin/suppliers_screen.dart`  
The suppliers list requires an active internet connection. Unlike order tracking, it has no SQLite offline fallback.

### ENH-006: Re-order functionality for cancelled orders
**File:** `lib/screens/rae/track_orders_screen.dart`  
Cancelled orders cannot be re-submitted from the Cancelled tab. A "Re-order" action would improve UX.

---

## ✅ Testing Checklists (still unverified)

The following test scenarios from V7_IMPLEMENTATION_SUMMARY.md have not been checked off:

### RAE Cancelled Orders Tab
- [ ] Navigate to Track Orders from RAE Dashboard
- [ ] Verify 3 tabs appear: Active, Completed, Cancelled
- [ ] Tab counts update correctly based on order status
- [ ] Cancelled orders only appear in Cancelled tab
- [ ] Empty state shows when no cancelled orders exist
- [ ] Tapping a cancelled order shows order details with red header

### Admin Suppliers Screen
- [ ] Tap "Suppliers" quick action tile from Admin Dashboard
- [ ] Verify suppliers list loads from Supabase
- [ ] Search filters work correctly (by name or district)
- [ ] Stat cards show correct counts
- [ ] Pull-to-refresh reloads data
- [ ] Empty state appears when no suppliers or search returns no results

### Multi-Stage Order Approval Workflow
- [ ] RAE places order → status `pending`
- [ ] SME (same district) sees "Orders Pending Approval" card on dashboard
- [ ] SME approves → status becomes `sme_approved`
- [ ] Admin marks payment completed → status becomes `payment_completed`
- [ ] Admin approves → status becomes `admin_approved`
- [ ] Supplier approves → status becomes `supplier_approved`
- [ ] Order marked dispatched → status becomes `dispatched`
- [ ] Order delivered → status becomes `delivered`
- [ ] SME reject → status becomes `cancelled`

### FCM Notifications (after BUG-001 to BUG-007 are fixed)
- [ ] FCM token appears in Supabase `profiles` after login
- [ ] Token is cleared from DB after logout
- [ ] Chat message on Device A triggers notification on Device B (background)
- [ ] Advisory request triggers notification on all district SME devices
- [ ] Advisory acceptance triggers notification on RAE device
- [ ] Order dispatch triggers notification on RAE device

---

## 📊 Summary

| ID | Severity | Status | Description |
|---|---|---|---|
| BUG-001 | 🔴 High | Open | Chat notifications not sent |
| BUG-002 | 🔴 High | Open | Advisory request notification missing |
| BUG-003 | 🔴 High | Open | Advisory accepted notification missing |
| BUG-004 | 🔴 High | Open | Order dispatch notification missing |
| BUG-005 | 🔴 High | Open | FCM token not cleared on logout |
| BUG-006 | 🟠 Medium | Open | Cloud Functions not deployed |
| BUG-007 | 🟠 Medium | Open | FCM Supabase migration may not be applied |
| BUG-008 | 🟠 Medium | Open | Approval workflow migration may not be applied |
| BUG-009 | 🟡 Medium | Open | Supplier "View Performance" is a stub |
| BUG-010 | 🟡 Medium | Open | RAE Earnings screen uses hardcoded data |
| ENH-001–006 | 🟢 Low | Backlog | Polish & enhancements |
