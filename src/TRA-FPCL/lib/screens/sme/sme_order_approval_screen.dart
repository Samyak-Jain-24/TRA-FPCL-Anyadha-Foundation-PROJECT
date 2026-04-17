import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/sme_service.dart';
import '../../services/admin_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// SME Order Approval Screen - Stage 1 of multi-stage approval
/// 
/// Flow: RAE places order → **SME approves** → Payment → Admin → Supplier → Dispatch
class SmeOrderApprovalScreen extends StatefulWidget {
  final SmeService? smeService;
  final String? smeUid;

  const SmeOrderApprovalScreen({super.key, this.smeService, this.smeUid});

  @override
  State<SmeOrderApprovalScreen> createState() => _SmeOrderApprovalScreenState();
}

class _SmeOrderApprovalScreenState extends State<SmeOrderApprovalScreen> {
  static const _purple = Color(0xFF7B2FDC);
  static const _green = Color(0xFF16A34A);

  late final SmeService _smeService;
  late final String _uid;

  String _smeDistrict = '';
  String _smeName = '';
  bool _loading = true;
  List<OrderSummary> _pendingOrders = [];

  @override
  void initState() {
    super.initState();
    _smeService = widget.smeService ?? SmeService();
    String fallbackUid = '';
    if (widget.smeUid == null) {
      try {
        fallbackUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    _uid = widget.smeUid ?? fallbackUid;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);

    try {
      // Get SME profile
      final profile = await _smeService.getSmeProfile(_uid);
      _smeDistrict = profile['district'] ?? '';
      _smeName = profile['name'] ?? 'District Advisor';

      // Get pending orders from district
      final rawOrders = await _smeService.getPendingOrdersForDistrict(_smeDistrict);
      
      // Enrich orders with RAE details
      final enrichedOrders = <OrderSummary>[];
      for (final order in rawOrders) {
        final raeUid = order['rae_uid']?.toString() ?? '';
        final raeProfile = await _smeService.getRaeProfile(raeUid);

        final itemsCount = await _smeService.getOrderItemsCount(order['id'].toString());

        enrichedOrders.add(OrderSummary(
          id: order['id'].toString(),
          displayId: order['id'].toString().length >= 6 ? 'ORD${order['id'].toString().substring(0, 6).toUpperCase().replaceAll('-', '')}' : 'ORDER',
          raeUid: raeUid,
          raeName: raeProfile?['name']?.toString() ?? 'RAE Agent',
          raeCode: 'RAE-${(_smeDistrict).substring(0, 3).toUpperCase()}-001',
          district: raeProfile?['district']?.toString() ?? _smeDistrict,
          totalAmount: (order['total_amount'] as num?)?.toDouble() ?? 0,
          itemCount: itemsCount,
          status: order['status']?.toString() ?? 'pending',
          createdAt: DateTime.tryParse(order['created_at']?.toString() ?? '') ?? DateTime.now(),
        ));
      }

      if (mounted) {
        setState(() {
          _pendingOrders = enrichedOrders;
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('⚠️ Error loading orders: $e');
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF7B2FDC), Color(0xFF5B1FA8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(4, 12, 16, 16),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TextLocalized(
                  'Order Approvals',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                TextLocalized(
                  '$_smeDistrict District • $_smeName',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextLocalized(
              '${_pendingOrders.length}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_pendingOrders.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _pendingOrders.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) => _buildOrderCard(_pendingOrders[index]),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          TextLocalized(
            'No pending orders',
            style: TextStyle(fontSize: 16, color: Colors.grey[500]),
          ),
          const SizedBox(height: 8),
          TextLocalized(
            'All orders from your district have been processed',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(OrderSummary order) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _purple.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _purple.withValues(alpha: 0.05),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: _purple,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: TextLocalized(
                    order.displayId,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        order.raeName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF111827),
                        ),
                      ),
                      TextLocalized(
                        order.raeCode,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Details
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildDetailRow(Icons.location_on_outlined, 'District', order.district),
                const SizedBox(height: 8),
                _buildDetailRow(Icons.access_time, 'Placed', _formatDate(order.createdAt)),
                const SizedBox(height: 8),
                _buildDetailRow(Icons.shopping_cart_outlined, 'Items', '${order.itemCount} items'),
                const SizedBox(height: 12),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const TextLocalized(
                      'Total Amount',
                      style: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    TextLocalized(
                      '₹${order.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: _green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Action buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _handleReject(order),
                    icon: const Icon(Icons.close, size: 18),
                    label: const TextLocalized('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red[700],
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: BorderSide(color: Colors.red[300]!),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => _handleApprove(order),
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const TextLocalized('Approve Order'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 2,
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

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF6B7280)),
        const SizedBox(width: 8),
        TextLocalized(
          '$label: ',
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF6B7280),
          ),
        ),
        Expanded(
          child: TextLocalized(
            value,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF111827),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min ago';
    } else if (diff.inHours < 24) {
      return '${diff.inHours} hr ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  Future<void> _handleApprove(OrderSummary order) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const TextLocalized('Approve Order'),
        content: TextLocalized(
          'Approve order ${order.displayId} for ${order.raeName}?\n\n'
          'Amount: ₹${order.totalAmount.toStringAsFixed(2)}\n'
          'District: ${order.district}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TextLocalized('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: _green),
            child: const TextLocalized('Approve'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await _smeService.approveOrder(
        order.id,
        _uid,
        _smeName,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('✅ ${order.displayId} approved - Pending payment'),
            backgroundColor: _green,
          ),
        );
        _loadData(); // Refresh list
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

  Future<void> _handleReject(OrderSummary order) async {
    final reasonController = TextEditingController();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const TextLocalized('Reject Order'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextLocalized('Order ${order.displayId} will be cancelled.'),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason for rejection',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const TextLocalized('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const TextLocalized('Reject'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final reason = reasonController.text.trim().isEmpty
          ? 'Rejected by SME'
          : reasonController.text.trim();

      await _smeService.rejectOrder(order.id, reason);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('${order.displayId} rejected'),
            backgroundColor: Colors.orange,
          ),
        );
        _loadData(); // Refresh list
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
}
