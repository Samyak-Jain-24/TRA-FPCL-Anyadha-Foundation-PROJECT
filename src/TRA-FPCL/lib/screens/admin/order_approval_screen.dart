import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../services/admin_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// Order Approval Screen
///
/// Matches mockscreen:
///   – Blue header with back arrow "Order Approval"
///   – Segmented tab: Pending (N) | Approved (N)
///   – Pending cards: ORD id, RAE name+code, district+date, View Details, Approve/Reject
///   – Approved cards: ORD id, RAE info, total (green), approvedBy, date, Generate PO
class OrderApprovalScreen extends StatefulWidget {
  const OrderApprovalScreen({super.key});

  @override
  State<OrderApprovalScreen> createState() => _OrderApprovalScreenState();
}

class _OrderApprovalScreenState extends State<OrderApprovalScreen> {
  static const _blue = Color(0xFF2563EB);
  static const _green = Color(0xFF16A34A);
  static const _orange = Color(0xFFF97316);

  final _service = AdminService();
  final _adminUser = firebase_auth.FirebaseAuth.instance.currentUser;

  int _selectedTab =
      0; // 0=SME Pending, 1=Payment Completed, 2=Admin Approved, 3=Supplier Approved, 4=Dispatched

  List<OrderSummary> _smePending = [];
  List<OrderSummary> _paymentCompleted = [];
  List<OrderSummary> _adminApproved = [];
  List<OrderSummary> _supplierApproved = [];
  List<OrderSummary> _dispatched = [];
  bool _loadingSmePending = true;
  bool _loadingPaymentCompleted = true;
  bool _loadingAdminApproved = true;
  bool _loadingSupplierApproved = true;
  bool _loadingDispatched = true;

  String get _adminName =>
      _adminUser?.displayName ?? _adminUser?.phoneNumber ?? 'Admin User';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    _loadSmePending();
    _loadPaymentCompleted();
    _loadAdminApproved();
    _loadSupplierApproved();
    _loadDispatched();
  }

  Future<void> _loadSmePending() async {
    setState(() => _loadingSmePending = true);
    final orders = await _service.getAllOrders(status: 'pending');
    if (mounted) {
      setState(() {
        _smePending = orders;
        _loadingSmePending = false;
      });
    }
  }

  Future<void> _loadPaymentCompleted() async {
    setState(() => _loadingPaymentCompleted = true);
    final orders = await _service.getAllOrders(status: 'payment_completed');
    if (mounted) {
      setState(() {
        _paymentCompleted = orders;
        _loadingPaymentCompleted = false;
      });
    }
  }

  Future<void> _loadAdminApproved() async {
    setState(() => _loadingAdminApproved = true);
    final orders = await _service.getAllOrders(status: 'admin_approved');
    if (mounted) {
      setState(() {
        _adminApproved = orders;
        _loadingAdminApproved = false;
      });
    }
  }

  Future<void> _loadSupplierApproved() async {
    setState(() => _loadingSupplierApproved = true);
    final orders = await _service.getAllOrders(status: 'supplier_approved');
    if (mounted) {
      setState(() {
        _supplierApproved = orders;
        _loadingSupplierApproved = false;
      });
    }
  }

  Future<void> _loadDispatched() async {
    setState(() => _loadingDispatched = true);
    final orders = await _service.getAllOrders(status: 'dispatched');
    if (mounted) {
      setState(() {
        _dispatched = orders;
        _loadingDispatched = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            _buildTabBar(),
            Expanded(
              child: IndexedStack(
                index: _selectedTab,
                children: [
                  _buildSmePendingList(),
                  _buildPaymentCompletedList(),
                  _buildAdminApprovedList(),
                  _buildSupplierApprovedList(),
                  _buildDispatchedList(),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'refresh',
        backgroundColor: _green,
        foregroundColor: Colors.white,
        onPressed: _loadAll,
        child: const Icon(Icons.refresh),
      ),
    );
  }

  // --- Header ---------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    return Container(
      width: double.infinity,
      color: _blue,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.arrow_back, color: Colors.white, size: 20),
                SizedBox(width: 8),
                TextLocalized(
                  'Order Approval',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Tab Bar --------------------------------------------------------------

  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _tab(0, 'SME Pending', _smePending.length, _loadingSmePending),
            _tab(
              1,
              'Payment Done',
              _paymentCompleted.length,
              _loadingPaymentCompleted,
            ),
            _tab(
              2,
              'Admin Approved',
              _adminApproved.length,
              _loadingAdminApproved,
            ),
            _tab(
              3,
              'Supplier OK',
              _supplierApproved.length,
              _loadingSupplierApproved,
            ),
            _tab(4, 'Dispatched', _dispatched.length, _loadingDispatched),
          ],
        ),
      ),
    );
  }

  Widget _tab(int index, String label, int count, bool loading) {
    final isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? _blue : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: _blue.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: TextLocalized(
            loading ? label : '$label ($count)',
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
              color: isSelected ? Colors.white : const Color(0xFF6B7280),
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  // --- SME Pending List (Bypass Option) ------------------------------------

  Widget _buildSmePendingList() {
    if (_loadingSmePending) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_smePending.isEmpty) {
      return _emptyState(
        'No orders waiting for SME approval',
        Icons.hourglass_top,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadSmePending,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _smePending.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildSmePendingCard(_smePending[index]),
      ),
    );
  }

  Widget _buildSmePendingCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        order.displayId,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                      ),
                      TextLocalized(
                        '${order.raeName} (${order.raeCode})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                        ),
                      ),
                      TextLocalized(
                        '${order.district} • ${_fmtDate(order.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
                _smePendingBadge(),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF3F4F6)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showOrderDetails(order),
                    icon: const Icon(Icons.remove_red_eye_outlined, size: 18),
                    label: const TextLocalized('View Details'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF374151),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _handleBypassSme(order),
                    icon: const Icon(Icons.bolt_outlined, size: 18),
                    label: const TextLocalized('Bypass SME'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Payment Completed List (Pending Admin Approval) ----------------------

  Widget _buildPaymentCompletedList() {
    if (_loadingPaymentCompleted) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_paymentCompleted.isEmpty) {
      return _emptyState(
        'No orders pending approval',
        Icons.check_circle_outline,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadPaymentCompleted,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _paymentCompleted.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildPaymentCompletedCard(_paymentCompleted[index]),
      ),
    );
  }

  Widget _buildPaymentCompletedCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // -- Order header --------------------------------------
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        order.displayId,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                      ),
                      TextLocalized(
                        '${order.raeName} (${order.raeCode})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                        ),
                      ),
                      TextLocalized(
                        '${order.district} • ${_fmtDate(order.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                      TextLocalized(
                        _hasPaymentReceipt(order)
                            ? 'Payment receipt uploaded'
                            : 'Payment received',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
                _pendingBadge(),
              ],
            ),
          ),
          // View Details link
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showOrderDetails(order),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.remove_red_eye_outlined,
                        size: 16,
                        color: Color(0xFF6B7280),
                      ),
                      SizedBox(width: 6),
                      TextLocalized(
                        'View Details',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                if (_hasPaymentReceipt(order))
                  TextButton.icon(
                    onPressed: () => _showPaymentReceiptPreview(order),
                    icon: const Icon(Icons.image_outlined, size: 16),
                    label: const TextLocalized('View Receipt'),
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF3F4F6)),
          // -- Buttons --------------------------------------------
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: () => _showApproveWithSupplierDialog(order),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const TextLocalized('Approve & Assign Supplier'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: () => _handleReject(order),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const TextLocalized('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF374151),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDispatchedList() {
    if (_loadingDispatched) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_dispatched.isEmpty) {
      return _emptyState('No dispatched orders', Icons.local_shipping_outlined);
    }
    return RefreshIndicator(
      onRefresh: _loadDispatched,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _dispatched.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildDispatchedCard(_dispatched[index]),
      ),
    );
  }

  Widget _buildDispatchedCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextLocalized(
                    order.displayId,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111827),
                    ),
                  ),
                  TextLocalized(
                    order.raeName,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF374151),
                    ),
                  ),
                  TextLocalized(
                    order.district,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  if (order.supplierApprovedBy != null)
                    TextLocalized(
                      'Supplier: ${order.supplierApprovedBy}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFBFDBFE)),
                  ),
                  child: const TextLocalized(
                    'In Transit',
                    style: TextStyle(
                      color: Color(0xFF1D4ED8),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextLocalized(
                  '\u20b9${order.totalAmount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: _green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- Admin Approved List --------------------------------------------------

  Widget _buildAdminApprovedList() {
    if (_loadingAdminApproved) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_adminApproved.isEmpty) {
      return _emptyState(
        'No admin approved orders yet',
        Icons.check_circle_outline,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadAdminApproved,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _adminApproved.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildAdminApprovedCard(_adminApproved[index]),
      ),
    );
  }

  Widget _buildAdminApprovedCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        order.displayId,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                      ),
                      TextLocalized(
                        order.raeName,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                        ),
                      ),
                      TextLocalized(
                        order.district,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
                _approvedBadge(),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 13),
                    children: [
                      const TextSpan(
                        text: 'Total: ',
                        style: TextStyle(color: Color(0xFF374151)),
                      ),
                      TextSpan(
                        text: '₹${order.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: _green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                TextLocalized(
                  'Approved by: ${order.adminApprovedBy ?? 'Admin User'}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF374151),
                  ),
                ),
                TextLocalized(
                  'Date: ${_fmtDate(order.adminApprovedAt ?? order.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF374151),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF3F4F6)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _showOrderDetails(order),
                    icon: const Icon(Icons.remove_red_eye_outlined, size: 18),
                    label: const TextLocalized('View Details'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF374151),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFFD1D5DB)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _showAssignSupplierDialog(order),
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const TextLocalized('Assign / Reassign Supplier'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Supplier Approved List -----------------------------------------------

  Widget _buildSupplierApprovedList() {
    if (_loadingSupplierApproved) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_supplierApproved.isEmpty) {
      return _emptyState(
        'No supplier approved orders yet',
        Icons.local_shipping_outlined,
      );
    }
    return RefreshIndicator(
      onRefresh: _loadSupplierApproved,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _supplierApproved.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) =>
            _buildSupplierApprovedCard(_supplierApproved[index]),
      ),
    );
  }

  Widget _buildSupplierApprovedCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        order.displayId,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF111827),
                        ),
                      ),
                      TextLocalized(
                        '${order.raeName} (${order.raeCode})',
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF374151),
                        ),
                      ),
                      TextLocalized(
                        order.district,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                      if (order.supplierApprovedBy != null)
                        TextLocalized(
                          'Supplier: ${order.supplierApprovedBy}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: const TextLocalized(
                    'Ready',
                    style: TextStyle(
                      color: Color(0xFF16A34A),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 13),
                children: [
                  const TextSpan(
                    text: 'Total: ',
                    style: TextStyle(color: Color(0xFF374151)),
                  ),
                  TextSpan(
                    text: '₹${order.totalAmount.toStringAsFixed(0)}',
                    style: const TextStyle(
                      color: _green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: Color(0xFFF3F4F6)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _showOrderDetails(order),
                        icon: const Icon(
                          Icons.remove_red_eye_outlined,
                          size: 18,
                        ),
                        label: const TextLocalized('View Details'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF374151),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: const BorderSide(color: Color(0xFFD1D5DB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () => _showGeneratePO(order),
                        icon: const Icon(Icons.description_outlined, size: 18),
                        label: const TextLocalized('Generate PO'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showAssignDeliveryPartnerDialog(order),
                    icon: const Icon(Icons.local_shipping_outlined, size: 18),
                    label: const TextLocalized(
                      'Assign Delivery Partner & Dispatch',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _orange,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Actions --------------------------------------------------------------

  void _handleBypassSme(OrderSummary order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const TextLocalized('Bypass SME Approval'),
        content: TextLocalized(
          'SME has not responded for ${order.displayId}.\n\nProceed with FPCL Admin override to move this order to payment stage?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TextLocalized('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _orange,
              foregroundColor: Colors.white,
            ),
            child: const TextLocalized('Bypass SME'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    final adminUid = _adminUser?.uid ?? '';
    if (adminUid.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextLocalized('Admin session missing. Sign in again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    try {
      await _service.bypassSmeApproval(
        orderId: order.id,
        adminUid: adminUid,
        adminName: _adminName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized(
              '${order.displayId} moved to SME approved (admin bypass)',
            ),
            backgroundColor: _orange,
          ),
        );
        _loadAll();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('Failed to bypass SME: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _handleApprove(OrderSummary order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const TextLocalized('Approve Order'),
        content: TextLocalized(
          'Approve ${order.displayId} from ${order.raeName}?\n\nAmount: ₹${order.totalAmount.toStringAsFixed(0)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TextLocalized('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
            ),
            child: const TextLocalized('Approve'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _service.approveByAdmin(order.id, _adminName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('${order.displayId} approved by Admin'),
            backgroundColor: _green,
          ),
        );
        _loadAll();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _handleReject(OrderSummary order) async {
    final reasonCtrl = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const TextLocalized('Reject Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextLocalized('Reject ${order.displayId} from ${order.raeName}?'),
            if (order.paymentStatus == 'completed') ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7ED),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFED7AA)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      color: Color(0xFFF97316),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: TextLocalized(
                        'Payment was completed. Refund will be automatically initiated.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration: const InputDecoration(
                labelText: 'Reason (required)',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TextLocalized('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const TextLocalized('Reject'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final reason = reasonCtrl.text.trim();
    if (reason.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextLocalized('Please provide a rejection reason'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    try {
      // Use rejectOrderWithRefund for automatic refund handling
      final result = await _service.rejectOrderWithRefund(
        order.id,
        _adminName,
        reason,
      );

      if (mounted) {
        String message = '${order.displayId} rejected';
        if (result['needsRefund'] == true) {
          message += '\nRefund initiated: ${result['refundReference']}';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized(message),
            duration: const Duration(seconds: 4),
          ),
        );
        _loadAll();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showOrderDetails(OrderSummary order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextLocalized(
                order.displayId,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              _detailRow('RAE:', order.raeName),
              _detailRow('Code:', order.raeCode),
              _detailRow('District:', order.district),
              _detailRow('Date:', _fmtDate(order.createdAt)),
              _detailRow('Total:', '₹${order.totalAmount.toStringAsFixed(0)}'),
              _detailRow('Status:', order.status.toUpperCase()),
              if (order.paymentReference != null &&
                  order.paymentReference!.isNotEmpty)
                _detailRow('Payment Ref:', order.paymentReference!),
              if (_hasPaymentReceipt(order))
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => _showPaymentReceiptPreview(order),
                    icon: const Icon(Icons.remove_red_eye_outlined, size: 18),
                    label: const TextLocalized('Open Payment Receipt'),
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 0,
                        vertical: 0,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              const TextLocalized(
                'Items',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Divider(),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _service.getOrderItems(order.id),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data!;
                    if (items.isEmpty) {
                      return const TextLocalized(
                        'No items found.',
                        style: TextStyle(color: Colors.grey),
                      );
                    }
                    return ListView.separated(
                      controller: sc,
                      itemCount: items.length,
                      separatorBuilder: (context, index) =>
                          const Divider(height: 1, color: Color(0xFFF0F0F0)),
                      itemBuilder: (ctx, i) {
                        final item = items[i];
                        final name = item['product_name']?.toString() ?? '';
                        final qty = (item['quantity'] as num?)?.toInt() ?? 0;
                        final ppu =
                            (item['price_per_unit'] as num?)?.toDouble() ?? 0;
                        final total =
                            (item['total_price'] as num?)?.toDouble() ?? 0;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TextLocalized(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13,
                                      ),
                                    ),
                                    TextLocalized(
                                      '₹${ppu.toStringAsFixed(0)} × $qty',
                                      style: const TextStyle(
                                        color: Color(0xFF6B7280),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              TextLocalized(
                                '₹${total.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showGeneratePO(OrderSummary order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.description_outlined,
                    color: _blue,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextLocalized(
                      'Purchase Order — ${order.displayId}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _detailRow('PO Number:', 'PO-${order.displayId}'),
              _detailRow('Date:', _fmtDate(DateTime.now())),
              _detailRow('RAE:', '${order.raeName} (${order.raeCode})'),
              _detailRow('District:', order.district),
              if (order.supplierApprovedBy != null)
                _detailRow('Supplier:', order.supplierApprovedBy!),
              if (order.adminApprovedBy != null)
                _detailRow('Approved by:', order.adminApprovedBy!),
              const SizedBox(height: 12),
              const TextLocalized(
                'Line Items',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Divider(),
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _service.getOrderItems(order.id),
                  builder: (ctx, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = snap.data!;
                    double subtotal = 0;
                    for (final i in items) {
                      subtotal += (i['total_price'] as num?)?.toDouble() ?? 0;
                    }
                    return Column(
                      children: [
                        Expanded(
                          child: ListView.builder(
                            controller: sc,
                            itemCount: items.length,
                            itemBuilder: (ctx, i) {
                              final item = items[i];
                              final name =
                                  item['product_name']?.toString() ?? '';
                              final qty =
                                  (item['quantity'] as num?)?.toInt() ?? 0;
                              final ppu =
                                  (item['price_per_unit'] as num?)
                                      ?.toDouble() ??
                                  0;
                              final total =
                                  (item['total_price'] as num?)?.toDouble() ??
                                  0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          TextLocalized(
                                            name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w500,
                                              fontSize: 13,
                                            ),
                                          ),
                                          TextLocalized(
                                            '₹${ppu.toStringAsFixed(0)} × $qty',
                                            style: const TextStyle(
                                              color: Color(0xFF6B7280),
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    TextLocalized(
                                      '₹${total.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const TextLocalized(
                              'Total',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            TextLocalized(
                              '₹${subtotal.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: _green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              _exportPO(order, items);
                            },
                            icon: const Icon(
                              Icons.picture_as_pdf_outlined,
                              size: 18,
                            ),
                            label: const TextLocalized('Export as PDF'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showApproveWithSupplierDialog(OrderSummary order) async {
    final suppliers = await _service.getSuppliers();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (suppliers.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: TextLocalized(
            'No supplier accounts found. Create supplier profile first.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String? selectedUid = order.supplierUid;
    bool assigning = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: TextLocalized('Approve & Assign Supplier'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized('${order.displayId} • ${order.raeName}'),
                TextLocalized(order.district),
                if (_hasPaymentReceipt(order))
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _showPaymentReceiptPreview(order),
                      icon: const Icon(Icons.remove_red_eye_outlined, size: 16),
                      label: const TextLocalized('Open Payment Receipt'),
                      style: TextButton.styleFrom(
                        foregroundColor: _blue,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 0,
                          vertical: 0,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: suppliers.any((s) => s['uid'] == selectedUid)
                      ? selectedUid
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Supplier',
                    border: OutlineInputBorder(),
                  ),
                  items: suppliers
                      .map(
                        (s) => DropdownMenuItem<String>(
                          value: s['uid'],
                          child: TextLocalized(
                            '${s['name'] ?? 'Supplier'}${(s['district'] ?? '').toString().isNotEmpty ? ' (${s['district']})' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: assigning
                      ? null
                      : (value) {
                          setDialogState(() => selectedUid = value);
                        },
                ),
                const SizedBox(height: 8),
                const TextLocalized(
                  'Select the supplier to send this order to after admin approval.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: assigning ? null : () => Navigator.pop(ctx),
                child: const TextLocalized('Cancel'),
              ),
              ElevatedButton(
                onPressed: assigning
                    ? null
                    : () async {
                        if (selectedUid == null || selectedUid!.isEmpty) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: TextLocalized(
                                'Please select a supplier.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        final selectedSupplier = suppliers.firstWhere(
                          (s) => s['uid'] == selectedUid,
                        );
                        final supplierName =
                            selectedSupplier['name'] ?? 'Supplier';

                        setDialogState(() => assigning = true);
                        try {
                          await _service.approveByAdminWithSupplier(
                            orderId: order.id,
                            adminName: _adminName,
                            supplierUid: selectedUid!,
                          );

                          if (!mounted || !ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                '${order.displayId} approved and assigned to $supplierName',
                              ),
                              backgroundColor: _green,
                            ),
                          );
                          _loadAll();
                        } catch (e) {
                          if (!mounted || !ctx.mounted) return;
                          setDialogState(() => assigning = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                'Failed to approve order: $e',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                ),
                child: assigning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const TextLocalized('Approve & Assign'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAssignSupplierDialog(OrderSummary order) async {
    final suppliers = await _service.getSuppliers();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);

    if (suppliers.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: TextLocalized(
            'No supplier accounts found. Create supplier profile first.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String? selectedUid = order.supplierUid;
    bool assigning = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: TextLocalized('Assign Supplier for ${order.displayId}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized('${order.raeName} • ${order.district}'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: suppliers.any((s) => s['uid'] == selectedUid)
                      ? selectedUid
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Supplier',
                    border: OutlineInputBorder(),
                  ),
                  items: suppliers
                      .map(
                        (s) => DropdownMenuItem<String>(
                          value: s['uid'],
                          child: TextLocalized(
                            '${s['name'] ?? 'Supplier'}${(s['district'] ?? '').toString().isNotEmpty ? ' (${s['district']})' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: assigning
                      ? null
                      : (value) {
                          setDialogState(() => selectedUid = value);
                        },
                ),
                const SizedBox(height: 8),
                const TextLocalized(
                  'Use this when supplier reports stock unavailability and order must be redirected.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: assigning ? null : () => Navigator.pop(ctx),
                child: const TextLocalized('Cancel'),
              ),
              ElevatedButton(
                onPressed: assigning
                    ? null
                    : () async {
                        if (selectedUid == null || selectedUid!.isEmpty) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: TextLocalized(
                                'Please select a supplier.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        final selectedSupplier = suppliers.firstWhere(
                          (s) => s['uid'] == selectedUid,
                        );
                        final supplierName =
                            selectedSupplier['name'] ?? 'Supplier';

                        setDialogState(() => assigning = true);
                        try {
                          await _service.assignSupplierToOrder(
                            orderId: order.id,
                            supplierUid: selectedUid!,
                          );

                          if (!mounted || !ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                '${order.displayId} assigned to $supplierName',
                              ),
                              backgroundColor: _green,
                            ),
                          );
                          _loadAll();
                        } catch (e) {
                          if (!mounted || !ctx.mounted) return;
                          setDialogState(() => assigning = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                'Failed to assign supplier: $e',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                ),
                child: assigning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const TextLocalized('Assign Supplier'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _showAssignDeliveryPartnerDialog(OrderSummary order) async {
    final partners = await _service.getDeliveryPartners();
    if (!mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    if (partners.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: TextLocalized(
            'No delivery partner accounts found. Onboard delivery partners first.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String? selectedUid = partners.first['uid'];
    bool assigning = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: TextLocalized(
              'Assign Delivery Partner for ${order.displayId}',
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized('${order.raeName} • ${order.district}'),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: partners.any((p) => p['uid'] == selectedUid)
                      ? selectedUid
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Delivery Partner',
                    border: OutlineInputBorder(),
                  ),
                  items: partners
                      .map(
                        (p) => DropdownMenuItem<String>(
                          value: p['uid'],
                          child: TextLocalized(
                            '${p['name'] ?? 'Delivery Partner'}${(p['district'] ?? '').toString().isNotEmpty ? ' (${p['district']})' : ''}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: assigning
                      ? null
                      : (value) {
                          setDialogState(() => selectedUid = value);
                        },
                ),
                const SizedBox(height: 8),
                const TextLocalized(
                  'Admin fallback dispatch when operational delays occur. This will generate RAE OTP for delivery confirmation.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: assigning ? null : () => Navigator.pop(ctx),
                child: const TextLocalized('Cancel'),
              ),
              ElevatedButton(
                onPressed: assigning
                    ? null
                    : () async {
                        if (selectedUid == null || selectedUid!.isEmpty) {
                          messenger.showSnackBar(
                            const SnackBar(
                              content: TextLocalized(
                                'Please select a delivery partner.',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }

                        final selectedPartner = partners.firstWhere(
                          (p) => p['uid'] == selectedUid,
                        );
                        final partnerName =
                            selectedPartner['name'] ?? 'Delivery Partner';

                        setDialogState(() => assigning = true);
                        try {
                          await _service.assignDeliveryPartnerAndDispatch(
                            orderId: order.id,
                            deliveryPartnerUid: selectedUid!,
                            deliveryPartnerName: partnerName,
                            adminName: _adminName,
                          );

                          if (!mounted || !ctx.mounted) return;
                          Navigator.pop(ctx);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                '${order.displayId} dispatched via $partnerName',
                              ),
                              backgroundColor: _green,
                            ),
                          );
                          _loadAll();
                        } catch (e) {
                          if (!mounted || !ctx.mounted) return;
                          setDialogState(() => assigning = false);
                          messenger.showSnackBar(
                            SnackBar(
                              content: TextLocalized(
                                'Failed to dispatch order: $e',
                              ),
                              backgroundColor: Colors.red,
                            ),
                          );
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  foregroundColor: Colors.white,
                ),
                child: assigning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const TextLocalized('Assign & Dispatch'),
              ),
            ],
          );
        },
      ),
    );
  }

  // --- PDF Export -----------------------------------------------------------

  Future<void> _exportPO(
    OrderSummary order,
    List<Map<String, dynamic>> items,
  ) async {
    try {
      final doc = pw.Document();
      final double subtotal = items.fold(
        0,
        (sum, i) => sum + ((i['total_price'] as num?)?.toDouble() ?? 0),
      );
      final double gst = subtotal * 0.18;
      final double grandTotal = subtotal + gst;

      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(40),
          build: (pw.Context ctx) => [
            // -- Logo / Title row ------------------------------------------
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'FPCL - Purchase Order',
                      style: pw.TextStyle(
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.blue800,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Farmer Producer Company Limited',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'PO-${order.displayId}',
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Date: ${_fmtDate(DateTime.now())}',
                      style: const pw.TextStyle(
                        fontSize: 10,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            pw.Divider(color: PdfColors.blue800, thickness: 1.5),
            pw.SizedBox(height: 12),
            // -- Party Details ---------------------------------------------
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Bill To:',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        order.raeName,
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                      pw.Text(
                        order.raeCode,
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                      pw.Text(
                        'District: ${order.district}',
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'Supply By:',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        order.supplierApprovedBy ?? 'Assigned Supplier',
                        style: const pw.TextStyle(fontSize: 11),
                      ),
                      if (order.adminApprovedBy != null) ...[
                        pw.SizedBox(height: 4),
                        pw.Text(
                          'Approved By:',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                        pw.Text(
                          order.adminApprovedBy!,
                          style: const pw.TextStyle(
                            fontSize: 10,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 20),
            // -- Line Items Table ------------------------------------------
            pw.Text(
              'Line Items',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13),
            ),
            pw.SizedBox(height: 8),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
              columnWidths: {
                0: const pw.FlexColumnWidth(4),
                1: const pw.FlexColumnWidth(1.5),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
              },
              children: [
                // Header
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.blue50),
                  children: [
                    _pdfCell('Product', isHeader: true),
                    _pdfCell(
                      'Qty',
                      isHeader: true,
                      align: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      'Rate (Rs)',
                      isHeader: true,
                      align: pw.Alignment.centerRight,
                    ),
                    _pdfCell(
                      'Amount (Rs)',
                      isHeader: true,
                      align: pw.Alignment.centerRight,
                    ),
                  ],
                ),
                // Items
                ...items.map((item) {
                  final name = item['product_name']?.toString() ?? '';
                  final qty = (item['quantity'] as num?)?.toInt() ?? 0;
                  final ppu = (item['price_per_unit'] as num?)?.toDouble() ?? 0;
                  final total = (item['total_price'] as num?)?.toDouble() ?? 0;
                  return pw.TableRow(
                    children: [
                      _pdfCell(name),
                      _pdfCell('$qty', align: pw.Alignment.centerRight),
                      _pdfCell(
                        ppu.toStringAsFixed(2),
                        align: pw.Alignment.centerRight,
                      ),
                      _pdfCell(
                        total.toStringAsFixed(2),
                        align: pw.Alignment.centerRight,
                      ),
                    ],
                  );
                }),
              ],
            ),
            pw.SizedBox(height: 12),
            // -- Totals ----------------------------------------------------
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Container(
                width: 220,
                child: pw.Column(
                  children: [
                    _totalsRow('Subtotal', subtotal),
                    _totalsRow('GST (18%)', gst),
                    pw.Divider(color: PdfColors.grey400),
                    _totalsRow('Grand Total', grandTotal, isTotal: true),
                  ],
                ),
              ),
            ),
            pw.SizedBox(height: 30),
            pw.Divider(color: PdfColors.grey400),
            pw.SizedBox(height: 8),
            pw.Text(
              'This is a computer-generated Purchase Order. No signature required.',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (format) async => doc.save(),
        name: 'PO-${order.displayId}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('PDF export failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  pw.Widget _pdfCell(
    String text, {
    bool isHeader = false,
    pw.Alignment align = pw.Alignment.centerLeft,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      alignment: align,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }

  pw.Widget _totalsRow(String label, double amount, {bool isTotal = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 3),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: isTotal ? 12 : 10,
              fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isTotal ? PdfColors.black : PdfColors.grey700,
            ),
          ),
          pw.Text(
            'Rs ${amount.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontSize: isTotal ? 12 : 10,
              fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: isTotal ? PdfColors.green800 : PdfColors.grey700,
            ),
          ),
        ],
      ),
    );
  }

  // --- Helpers --------------------------------------------------------------

  bool _hasPaymentReceipt(OrderSummary order) {
    return order.paymentReceiptUrl?.trim().isNotEmpty == true;
  }

  void _showPaymentReceiptPreview(OrderSummary order) {
    final receiptUrl = order.paymentReceiptUrl?.trim();
    if (receiptUrl == null || receiptUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextLocalized('No payment receipt uploaded for this order.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextLocalized(
                      'Payment Receipt • ${order.displayId}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.7,
                ),
                child: InteractiveViewer(
                  child: Image.network(
                    receiptUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: TextLocalized(
                        'Unable to preview this receipt image.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pendingBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7ED),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFED7AA)),
    ),
    child: const TextLocalized(
      'Pending',
      style: TextStyle(
        color: Color(0xFFF97316),
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _smePendingBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF7ED),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFFED7AA)),
    ),
    child: const TextLocalized(
      'SME Pending',
      style: TextStyle(
        color: Color(0xFFF97316),
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _approvedBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FDF4),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFBBF7D0)),
    ),
    child: const TextLocalized(
      'Approved',
      style: TextStyle(
        color: Color(0xFF16A34A),
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 13, color: Color(0xFF374151)),
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: value),
        ],
      ),
    ),
  );

  Widget _emptyState(String message, IconData icon) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 12),
        TextLocalized(
          message,
          style: TextStyle(color: Colors.grey[500], fontSize: 15),
        ),
      ],
    ),
  );

  String _fmtDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
