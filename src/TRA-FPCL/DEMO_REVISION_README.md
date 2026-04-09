# TRA FPCL Demo Revision README

This document is a fast revision guide for product demo, viva questions, and code walkthrough.
It is focused on the modules I majorly worked on:

- Authentication
- Chat system
- RAE dashboard
- Delivery flow (Supplier -> Delivery Partner -> RAE OTP confirmation)

---

## 1. Product Story in 45 Seconds

TRA FPCL is a role-based agri platform for order-to-delivery coordination between RAE, SME, Supplier, Delivery Partner, and Admin.

Core value:

- RAE can raise advisory requests and order inputs.
- Supplier handles bulk POs and dispatch.
- Delivery partner confirms delivery securely using OTP.
- Real-time chat and notifications reduce turnaround time.

Tech stack:

- Flutter app frontend
- Firebase Auth (phone OTP) + Firebase Messaging
- Supabase (Postgres + realtime)

---

## 2. System Architecture (Explain Clearly)

### Frontend

- Flutter screens by role (RAE, SME, Supplier, Delivery Partner).
- Service layer per domain (`auth_service`, `supplier_service`, `delivery_service`, etc.).

### Backend

- Firebase handles phone auth and identity token lifecycle.
- Supabase stores domain data (`profiles`, `orders`, `messages`, etc.).
- Cloud Functions send FCM notifications for chat/advisory/order events.

### Data identity model

- `profiles.uid` is Firebase UID (TEXT).
- `orders.id` is UUID.
- `orders.delivery_partner_uid` is TEXT referencing `profiles.uid`.

Important interview point: UID mismatch bugs happened when demo IDs were used where UUIDs were expected. This was fixed with validation guards.

---

## 3. Authentication Deep Dive

### Key workflow

1. User selects role and enters phone number.
2. Firebase sends OTP (`verifyPhoneNumber`).
3. OTP verification signs in Firebase user.
4. Profile is created/linked in Supabase with preserved role.
5. Role is cached locally for resilient routing.
6. Dashboard router opens role-specific screen.

### Code pointers

- App bootstrap and role-based routing: `lib/main.dart`
- OTP send/verify + profile sync: `lib/services/auth_service.dart`
- Sign-out and cleanup path: `AuthService.signOut()` in `lib/services/auth_service.dart`

### Design decisions to mention

- Role is pre-set before OTP send to avoid auto-verification race conditions.
- Profile sync has fallback linking logic for pre-registered users by phone.
- Local role cache helps during temporary Supabase/network failures.

### Common questions and strong answers

Q: Why Firebase Auth + Supabase together?
A: Firebase provides robust phone OTP auth; Supabase stores app business data and realtime tables. This split keeps auth and domain data responsibilities clear.

Q: How do you prevent wrong-role routing?
A: Role is read from profile, verified, and cached. Existing stored role is preserved to avoid accidental role overwrites.

---

## 4. Chat System Deep Dive

### User-visible behavior

- RAE requests advisory.
- SME accepts and conversation becomes active.
- Both sides exchange messages in realtime.
- Read states and unread counters are updated.
- Push notification is sent to the other participant.

### Code pointers

- Advisory request creation: `lib/screens/rae/request_advisory_screen.dart`
- Realtime messaging UI + stream: `lib/screens/chat/chat_screen.dart`
- Message/Conversation tables schema: `SUPABASE_TABLES.sql`, `SUPABASE_MIGRATION_ADVISORY.sql`

### Chat technical flow

1. `request_advisory_screen` inserts row in `conversations` with `status='pending'`.
2. Chat screen subscribes with Supabase stream on `messages` by conversation id.
3. Sending message inserts into `messages` and updates `conversations.last_message`.
4. Best-effort FCM chat notification is triggered via `FCMSenderService.sendChatNotification`.

### Product reasoning to say in demo

- Advisory first, chat second: prevents unsolicited conversations and keeps SME workload district-scoped.
- Realtime stream gives immediate user feedback without polling loops.

---

## 5. RAE Dashboard Deep Dive

### What RAE can do

- Order inputs
- Track orders with multi-stage status visibility
- Request advisory and open conversations
- View OTP cards for dispatched orders
- Access farmers and advisories sections

### Code pointers

- Main RAE dashboard: `lib/screens/dashboard/rae_dashboard.dart`
- Order tracking screen: `lib/screens/rae/track_orders_screen.dart`

### Key implementation notes

- Active order status set includes old and new workflow states (`pending` -> `dispatched`).
- Dashboard renders a dedicated dispatched OTP section:
  - Shows only RAE-owned orders where `status='dispatched'` and `delivery_otp` exists.
  - Allows one-tap OTP copy for sharing with delivery partner.

This is a very good point to demonstrate security and workflow handoff discipline.

---

## 6. Delivery Flow Deep Dive (Most Important Demo Track)

### End-to-end flow

1. Supplier picks delivery partner and dispatches PO.
2. System writes:
   - `orders.status='dispatched'`
   - `orders.delivery_partner_uid`
   - `orders.delivery_otp` and `delivery_otp_generated_at`
3. RAE sees OTP card and shares OTP to delivery partner.
4. Delivery partner enters OTP to confirm delivery.
5. Backend verifies partner ownership + OTP + expiry window.
6. Order moves to `delivered` and OTP fields are cleared.

### Code pointers

- Supplier dispatch logic: `lib/services/supplier_service.dart`
- Delivery partner verification logic: `lib/services/delivery_service.dart`
- Delivery partner UI: `lib/screens/dashboard/delivery_partner_dashboard.dart`

### Guardrails I implemented (important to say)

- Dispatch fails if delivery partner UID is empty.
- Dispatch checks that `orders.delivery_partner_uid` column is available.
- Supplier write paths reject non-UUID order ids to prevent demo-id corruption.
- Supplier cannot manually mark `dispatched` order as delivered when OTP flow is active.

### Product/security angle

- OTP acts as proof-of-delivery from field-side actor (RAE/customer context).
- Partner-specific assignment prevents unauthorized confirmation by another delivery account.

---

## 7. Database and Status Model You Should Memorize

### Critical tables

- `profiles`
- `orders`
- `order_items`
- `conversations`
- `messages`
- `notifications`

### `orders.status` values currently used in app logic

- `pending`
- `confirmed`
- `processing`
- `shipped`
- `sme_approved`
- `payment_completed`
- `admin_approved`
- `supplier_approved`
- `dispatched`
- `delivered`
- `cancelled`

Presentation tip: mention that DB constraint must include all used statuses. Earlier failure happened due to outdated `orders_status_check`.

---

## 8. Suggested Live Demo Script (8-12 Minutes)

1. Login using phone OTP.
2. Show role-based landing and explain identity model.
3. Open RAE dashboard:
   - Show action cards, active orders, advisory button.
4. Open Request Advisory:
   - Create request and mention district-scoped SME routing.
5. Open chat screen:
   - Send message and explain realtime + notification trigger.
6. Switch to Supplier:
   - Show bulk PO and dispatch with delivery partner.
7. Switch to RAE:
   - Show dispatched OTP card and copy action.
8. Switch to Delivery Partner:
   - Enter OTP and confirm delivery.
9. Return to tracking:
   - Show status transitioned to delivered.

If time permits:

- Show stock-unavailable reporting and admin reassignment path.

---

## 9. Product-Based Questions You May Get

Q: Why add OTP on delivery when partner is already authenticated?
A: Auth proves who is logged in. OTP proves field-level handoff happened with the RAE/customer side at delivery moment.

Q: What happens if wrong delivery partner tries to confirm?
A: Confirmation fails because `delivery_partner_uid` on order must match current partner UID.

Q: How do you avoid stale or replayed OTP?
A: OTP has generation timestamp and validity window; expired OTP is rejected.

Q: Why keep old statuses like `confirmed` with new workflow statuses?
A: Backward compatibility during migration. App and DB were aligned to support both while transitioning flows.

Q: What was the hardest bug?
A: Data contract mismatches: demo IDs vs UUIDs, missing DB columns, and outdated check constraints. Fixes were done at both app-guard and schema levels.

---

## 10. Quick Troubleshooting Checklist Before Demo

1. Ensure roles exist in `profiles` for SUPPLIER, RAE, DELIVERY_PARTNER.
2. Ensure test orders are real UUID rows in `orders`.
3. Ensure `orders.delivery_partner_uid` column exists.
4. Ensure `orders_status_check` includes `dispatched` and `supplier_approved`.
5. After SQL changes, run `NOTIFY pgrst, 'reload schema';`.
6. Restart app fully (not only hot reload) before final run.

---

## 11. Code Navigation Map (for Q&A)

- Entry and routing: `lib/main.dart`
- Auth service: `lib/services/auth_service.dart`
- RAE dashboard: `lib/screens/dashboard/rae_dashboard.dart`
- RAE advisory request: `lib/screens/rae/request_advisory_screen.dart`
- Chat screen: `lib/screens/chat/chat_screen.dart`
- Supplier service (dispatch/report/invoice): `lib/services/supplier_service.dart`
- Delivery service (OTP verify): `lib/services/delivery_service.dart`
- Delivery partner dashboard: `lib/screens/dashboard/delivery_partner_dashboard.dart`
- Order tracking screen: `lib/screens/rae/track_orders_screen.dart`

---

## 12. One-Line Closing for Presentation

"I implemented role-aware authentication, realtime advisory chat, RAE operational dashboard, and an OTP-secured delivery confirmation flow with schema-aligned backend safeguards for production reliability."

---

## 13. Other Project Implementations (Full Scope)

Use this section when panel asks, "What else is implemented apart from your main modules?"

### A) Supplier portal enhancements

- Bulk purchase order grouping by district and date windows.
- Individual invoice generation marker via order notes metadata.
- Stock-unavailable escalation flow:
   - Supplier can report shortage.
   - Order is sent back to `admin_approved` for reassignment.
   - Admin notification is generated for action.
- Supplier cannot bypass OTP flow by manually force-closing dispatched orders.

Reference files:

- `lib/screens/dashboard/supplier_dashboard.dart`
- `lib/services/supplier_service.dart`
- `lib/screens/admin/order_approval_screen.dart`

### B) Admin workflow support

- Multi-stage order approval model integrated with service methods.
- Supplier assignment and reassignment path from admin queue.
- Delivery partner utilization and reporting reads in admin services.

Reference file:

- `lib/services/admin_service.dart`

### C) Payment and refund workflow (service layer)

- Payment completion updates and status transitions are supported.
- Refund tracking fields exist (`refund_status`, timestamps, references).
- Admin-side rejection/refund pathway is prepared at data/service level.

Reference files:

- `lib/services/payment_service.dart`
- `SUPABASE_MIGRATION_REFUND_ADDON.sql`

### D) Farmer management and district operations

- Farmer registration and listing for RAE operations.
- District-oriented profile and workflow routing.

Reference files:

- `lib/services/farmer_service.dart`
- `lib/screens/rae/farmer_list_screen.dart`

### E) Notifications and FCM integration

- Push trigger wiring is implemented for:
   - chat messages
   - advisory requests
   - advisory accepted events
   - order dispatch updates
- Local notification initialization and handling on app side.
- Cloud Functions side is integrated for sending FCM messages.

Reference files:

- `lib/services/notification_service.dart`
- `lib/services/fcm_sender_service.dart`
- `functions/src/index.ts`

### F) Realtime and offline resilience

- Supabase realtime streams power chat and dashboard sections.
- Offline sync/cache bootstrap is initialized during app startup.

Reference files:

- `lib/services/offline_sync_service.dart`
- realtime stream usages across dashboard/chat screens

### G) Localization / language support

- App localization delegates and language service integrated in app root.
- Localized text widget abstraction used in screens.

Reference files:

- `lib/services/language_service.dart`
- `lib/l10n/`
- `lib/widgets/text_localized.dart`

### H) Role-based dashboard routing

- Single auth wrapper routes user into RAE / SME / SUPPLIER / DELIVERY_PARTNER / ADMIN paths.
- Graceful fallback screen when profile cannot be loaded.

Reference file:

- `lib/main.dart`

### I) Database migrations and schema hardening completed

- Delivery partner assignment column migration.
- Delivery OTP columns migration.
- Multi-stage approval workflow migration.
- Advisory/chat schema migration.
- FCM migration SQL.

Reference files:

- `SUPABASE_MIGRATION_DELIVERY_PARTNER_PORTAL.sql`
- `SUPABASE_MIGRATION_DELIVERY_OTP.sql`
- `SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql`
- `SUPABASE_MIGRATION_ADVISORY.sql`
- `SUPABASE_MIGRATION_FCM.sql`

### J) Important candid note for viva

Implementation status is strongest in authentication, chat, RAE operations, and delivery OTP closure.
Payments and some admin/supplier reporting surfaces are partially integrated in UI but are already supported at schema/service level.

