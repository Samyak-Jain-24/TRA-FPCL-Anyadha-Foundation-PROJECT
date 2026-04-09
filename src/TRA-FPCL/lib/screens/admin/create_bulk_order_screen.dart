import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import '../../services/admin_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// Create Bulk Order Screen
///
/// Allows the admin to:
///   1. Select multiple pending RAE orders (with checkboxes)
///   2. Review the selected orders and total value
///   3. Choose a supplier from the list
///   4. Confirm and create a bulk purchase order
class CreateBulkOrderScreen extends StatefulWidget {
  const CreateBulkOrderScreen({super.key  });

  @override
  State<CreateBulkOrderScreen> createState() => _CreateBulkOrderScreenState();
}

class _CreateBulkOrderScreenState extends State<CreateBulkOrderScreen> {
  static const _blue = Color(0xFF2563EB);
  static const _green = Color(0xFF16A34A);

  final _service = AdminService();
  final _adminUser = firebase_auth.FirebaseAuth.instance.currentUser;

  List<OrderSummary> _pendingOrders = [];
  List<Map<String, String>> _suppliers = [];
  final Set<String> _selectedOrderIds = {};
  String? _selectedSupplierUid;
  String? _selectedSupplierName;
  bool _loadingOrders = true;
  bool _loadingSuppliers = true;
  bool _submitting = false;

  // 0 = select orders, 1 = choose supplier, 2 = review & confirm
  int _step = 0;

  String get _adminName =>
      _adminUser?.displayName ?? _adminUser?.phoneNumber ?? 'Admin User';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    _loadOrders();
    _loadSuppliers();
  }

  Future<void> _loadOrders() async {
    setState(() => _loadingOrders = true);
    final orders = await _service.getAllOrders(status: 'pending');
    if (mounted) {
      setState(() {
        _pendingOrders = orders;
        _loadingOrders = false;
      });
    }
  }

  Future<void> _loadSuppliers() async {
    setState(() => _loadingSuppliers = true);
    final suppliers = await _service.getSuppliers();
    if (mounted) {
      setState(() {
        _suppliers = suppliers;
        _loadingSuppliers = false;
      });
    }
  }

  List<OrderSummary> get _selectedOrders =>
      _pendingOrders.where((o) => _selectedOrderIds.contains(o.id)).toList();

  double get _selectedTotal =>
      _selectedOrders.fold(0, (sum, o) => sum + o.totalAmount);

  void _toggleOrder(String orderId) {
    setState(() {
      if (_selectedOrderIds.contains(orderId)) {
        _selectedOrderIds.remove(orderId);
      } else {
        _selectedOrderIds.add(orderId);
      }
    });
  }

  void _selectAll() {
    setState(() {
      if (_selectedOrderIds.length == _pendingOrders.length) {
        _selectedOrderIds.clear();
      } else {
        _selectedOrderIds.addAll(_pendingOrders.map((o) => o.id));
      }
    });
  }

  void _nextStep() {
    if (_step == 0 && _selectedOrderIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: TextLocalized('Select at least one order')),
      );
      return;
    }
    if (_step == 1 && _selectedSupplierUid == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: TextLocalized('Choose a supplier')),
      );
      return;
    }
    if (_step < 2) setState(() => _step++);
  }

  void _prevStep() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _submitBulkOrder() async {
    if (_selectedOrderIds.isEmpty || _selectedSupplierUid == null) return;

    setState(() => _submitting = true);

    try {
      final bulkPoId = await _service.approveAndAssignBulkOrder(
        orderIds: _selectedOrderIds.toList(),
        adminName: _adminName,
        supplierUid: _selectedSupplierUid!,
        supplierName: _selectedSupplierName ?? 'Supplier',
      );

      if (!mounted) return;

      showDialog( 
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.check_circle, color: Color(0xFF16A34A), size: 28),
              const SizedBox(width: 10),
              const TextLocalized('Bulk Order Created'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextLocalized('Bulk PO: $bulkPoId'),
              const SizedBox(height: 8),
              TextLocalized('${_selectedOrderIds.length} orders approved & grouped'),
              const SizedBox(height: 4),
              TextLocalized('Assigned to: $_selectedSupplierName'),
              const SizedBox(height: 4),
              TextLocalized('Total Value: ₹${_selectedTotal.toStringAsFixed(0)}'),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(ctx);
                Navigator.pop(context, true);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
              ),
              child: const TextLocalized('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextLocalized('Error: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            _buildStepper(),
            Expanded(
              child: IndexedStack(
                index: _step,
                children: [
                  _buildStep0SelectOrders(),
                  _buildStep1ChooseSupplier(),
                  _buildStep2ReviewConfirm(),
                ],
              ),
            ),
            _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  // --- Header ---------------------------------------------------------------

  Widget _buildHeader() {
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
                  'Create Bulk Order',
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

  // --- Step Indicator -------------------------------------------------------

  Widget _buildStepper() {
    const labels = ['Select Orders', 'Choose Supplier', 'Review & Confirm'];
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      child: Row(
        children: List.generate(3, (i) {
          final isActive = i == _step;
          final isDone = i < _step;
          return Expanded(
            child: Row(
              children: [
                if (i > 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: isDone ? _green : const Color(0xFFE5E7EB),
                    ),
                  ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDone
                            ? _green
                            : isActive
                                ? _blue
                                : const Color(0xFFE5E7EB),
                      ),
                      child: Center(
                        child: isDone
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 16)
                            : TextLocalized(
                                '${i + 1}',
                                style: TextStyle(
                                  color: isActive
                                      ? Colors.white
                                      : const Color(0xFF6B7280),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextLocalized(
                      labels[i],
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight:
                            isActive ? FontWeight.bold : FontWeight.normal,
                        color: isActive
                            ? _blue
                            : const Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
                if (i < 2 && i == 0)
                  Expanded(
                    child: Container(
                      height: 2,
                      color: _step > 0 ? _green : const Color(0xFFE5E7EB),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  // --- Step 0: Select Orders ------------------------------------------------

  Widget _buildStep0SelectOrders() {
    if (_loadingOrders) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_pendingOrders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 56, color: Colors.grey[400]),
            const SizedBox(height: 12),
            TextLocalized('No pending orders available',
                style: TextStyle(color: Colors.grey[500], fontSize: 15)),
          ],
        ),
      );
    }

    return Column(
      children: [
        // Select All bar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              GestureDetector(
                onTap: _selectAll,
                child: Row(
                  children: [
                    Icon(
                      _selectedOrderIds.length == _pendingOrders.length
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      color: _blue,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    TextLocalized(
                      _selectedOrderIds.length == _pendingOrders.length
                          ? 'Deselect All'
                          : 'Select All',
                      style:
                          const TextStyle(fontSize: 14, color: Color(0xFF374151)),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              TextLocalized(
                '${_selectedOrderIds.length} selected',
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF6B7280)),
              ),
              if (_selectedOrderIds.isNotEmpty) ...[
                const SizedBox(width: 8),
                TextLocalized(
                  '₹${_selectedTotal.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF16A34A),
                  ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        // Order list
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: _pendingOrders.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) =>
                _buildSelectableOrderCard(_pendingOrders[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildSelectableOrderCard(OrderSummary order) {
    final isSelected = _selectedOrderIds.contains(order.id);

    return GestureDetector(
      onTap: () => _toggleOrder(order.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0F9FF) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? _blue : const Color(0xFFE5E7EB),
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_box : Icons.check_box_outline_blank,
                color: isSelected ? _blue : const Color(0xFF9CA3AF),
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        TextLocalized(
                          order.displayId,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: TextLocalized(
                            '${order.itemCount} items',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.orange.shade700,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    TextLocalized(
                      '${order.raeName} (${order.raeCode})',
                      style: const TextStyle(
                          fontSize: 13, color: Color(0xFF374151)),
                    ),
                    TextLocalized(
                      '${order.district} • ${_fmtDate(order.createdAt)}',
                      style: const TextStyle(
                          fontSize: 12, color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ),
              TextLocalized(
                '₹${order.totalAmount.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF16A34A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- Step 1: Choose Supplier ----------------------------------------------

  Widget _buildStep1ChooseSupplier() {
    if (_loadingSuppliers) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_suppliers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.store_outlined, size: 56, color: Colors.grey[400]),
            const SizedBox(height: 12),
            TextLocalized('No suppliers available',
                style: TextStyle(color: Colors.grey[500], fontSize: 15)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextLocalized(
            'Choose a supplier for ${_selectedOrderIds.length} orders '
            '(₹${_selectedTotal.toStringAsFixed(0)})',
            style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: _suppliers.length,
            separatorBuilder: (context, index) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final supplier = _suppliers[index];
              final uid = supplier['uid'] ?? '';
              final name = supplier['name'] ?? '';
              final district = supplier['district'] ?? '';
              final isSelected = _selectedSupplierUid == uid;

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedSupplierUid = uid;
                    _selectedSupplierName = name;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFF0F9FF)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected ? _blue : const Color(0xFFE5E7EB),
                      width: isSelected ? 2 : 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        isSelected
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: isSelected ? _blue : const Color(0xFF9CA3AF),
                        size: 24,
                      ),
                      const SizedBox(width: 14),
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.indigo.shade50,
                        child: TextLocalized(
                          name.isNotEmpty ? name[0].toUpperCase() : 'S',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.indigo.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TextLocalized(
                              name,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF111827),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 13, color: Color(0xFF9CA3AF)),
                                const SizedBox(width: 4),
                                TextLocalized(
                                  district.isNotEmpty
                                      ? district
                                      : 'No district',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF6B7280)),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        const Icon(Icons.check_circle,
                            color: _green, size: 22),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- Step 2: Review & Confirm ---------------------------------------------

  Widget _buildStep2ReviewConfirm() {
    final orders = _selectedOrders;
    // Group by district
    final Map<String, List<OrderSummary>> byDistrict = {};
    for (final o in orders) {
      byDistrict.putIfAbsent(o.district, () => []).add(o);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Summary card
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF2563EB), Color(0xFF1D4ED8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TextLocalized(
                  'Bulk Order Summary',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _summaryItem('${orders.length}', 'Orders'),
                    _summaryItem(
                        '${byDistrict.keys.length}', 'Districts'),
                    _summaryItem(
                        '₹${_selectedTotal.toStringAsFixed(0)}', 'Total Value'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Supplier
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.indigo.shade50,
                  child: TextLocalized(
                    (_selectedSupplierName ?? 'S')[0].toUpperCase(),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.indigo.shade700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const TextLocalized('Assigned Supplier',
                          style: TextStyle(
                              fontSize: 12, color: Color(0xFF6B7280))),
                      TextLocalized(_selectedSupplierName ?? '',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const Icon(Icons.check_circle, color: _green, size: 22),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Orders by district
          const TextLocalized(
            'Orders Included',
            style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Color(0xFF111827)),
          ),
          const SizedBox(height: 12),

          ...byDistrict.entries.map((entry) {
            final district = entry.key;
            final distOrders = entry.value;
            final distTotal =
                distOrders.fold<double>(0, (s, o) => s + o.totalAmount);

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE5E7EB)),
              ),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: const BoxDecoration(
                      color: Color(0xFFF9FAFB),
                      borderRadius: BorderRadius.vertical(
                          top: Radius.circular(12)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 16, color: Color(0xFF6B7280)),
                        const SizedBox(width: 6),
                        TextLocalized(district,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14)),
                        const Spacer(),
                        TextLocalized(
                          '${distOrders.length} orders • ₹${distTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                              fontSize: 12, color: Color(0xFF6B7280)),
                        ),
                      ],
                    ),
                  ),
                  ...distOrders.map((o) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFF3F4F6)),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextLocalized(o.displayId,
                                      style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                  TextLocalized(
                                    '${o.raeName} • ${o.itemCount} items',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF6B7280)),
                                  ),
                                ],
                              ),
                            ),
                            TextLocalized(
                              '₹${o.totalAmount.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ],
                        ),
                      )),
                ],
              ),
            );
          }),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Widget _summaryItem(String value, String label) {
    return Column(
      children: [
        TextLocalized(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        TextLocalized(label,
            style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }

  // --- Bottom Bar -----------------------------------------------------------

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          if (_step > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: _prevStep,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Color(0xFFD1D5DB)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const TextLocalized('Back',
                    style: TextStyle(
                        fontSize: 15, color: Color(0xFF374151))),
              ),
            ),
          if (_step > 0) const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: _submitting
                  ? null
                  : _step == 2
                      ? _submitBulkOrder
                      : _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: _step == 2 ? _green : _blue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
                elevation: 2,
              ),
              child: _submitting
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : TextLocalized(
                      _step == 0
                          ? 'Next: Choose Supplier'
                          : _step == 1
                              ? 'Next: Review'
                              : 'Confirm & Create Bulk Order',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Helpers --------------------------------------------------------------

  String _fmtDate(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
