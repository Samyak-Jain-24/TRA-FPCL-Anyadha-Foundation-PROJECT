import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'order_detail_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

class TrackOrdersScreen extends StatefulWidget {
  const TrackOrdersScreen({super.key});

  @override
  State<TrackOrdersScreen> createState() => _TrackOrdersScreenState();
}

class _TrackOrdersScreenState extends State<TrackOrdersScreen>
    with SingleTickerProviderStateMixin {
  static const _green = Color(0xFF2E9B33);
  static const Set<String> _activeStatuses = {
    'pending',
    'confirmed',
    'sme_approved',
    'payment_completed',
    'admin_approved',
    'supplier_approved',
    'dispatched',
    'shipped',
  };

  late final TabController _tabController;
  final _supabase = Supabase.instance.client;
  final _fbUser = firebase_auth.FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOrderList(active: true),
                  _buildOrderList(active: false),
                  _buildOrderList(cancelled: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -- Header -------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    final uid = _fbUser?.uid ?? '';
    return Container(
      color: _green,
      padding: const EdgeInsets.fromLTRB(4, 12, 16, 16),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: TextLocalized(
              'Track Orders',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _supabase.from('orders').stream(primaryKey: ['id']),
            builder: (ctx, snap) {
              final all = snap.data ?? [];
              final mine = all.where((o) => o['rae_uid'] == uid).toList();
              final active = mine
                  .where(
                    (o) => _activeStatuses.contains(o['status']?.toString()),
                  )
                  .length;
              return TextLocalized(
                '$active active',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              );
            },
          ),
        ],
      ),
    );
  }

  // -- Tab bar -----------------------------------------------------------

  Widget _buildTabBar() {
    final uid = _fbUser?.uid ?? '';
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _supabase.from('orders').stream(primaryKey: ['id']),
      builder: (ctx, snap) {
        final all = snap.data ?? [];
        final mine = all.where((o) => o['rae_uid'] == uid).toList();
        final active = mine
            .where((o) => _activeStatuses.contains(o['status']?.toString()))
            .length;
        final completed = mine.where((o) => o['status'] == 'delivered').length;
        final cancelled = mine.where((o) => o['status'] == 'cancelled').length;

        return Container(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            labelColor: _green,
            unselectedLabelColor: const Color(0xFF9E9E9E),
            indicatorColor: _green,
            tabs: [
              Tab(text: 'Active ($active)'),
              Tab(text: 'Completed ($completed)'),
              Tab(text: 'Cancelled ($cancelled)'),
            ],
          ),
        );
      },
    );
  }

  // -- Order list --------------------------------------------------------

  Widget _buildOrderList({bool active = false, bool cancelled = false}) {
    final uid = _fbUser?.uid ?? '';
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _supabase.from('orders').stream(primaryKey: ['id']),
      builder: (ctx, snap) {
        if (snap.hasError) {
          return Center(child: TextLocalized('Error: ${snap.error}'));
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final all = snap.data!;
        final mine = all.where((o) => o['rae_uid'] == uid).toList()
          ..sort((a, b) {
            final da =
                DateTime.tryParse(a['created_at'] ?? '') ?? DateTime(2000);
            final db =
                DateTime.tryParse(b['created_at'] ?? '') ?? DateTime(2000);
            return db.compareTo(da);
          });

        final filtered = cancelled
            ? mine.where((o) => o['status'] == 'cancelled').toList()
            : active
            ? mine
                  .where(
                    (o) => _activeStatuses.contains(o['status']?.toString()),
                  )
                  .toList()
            : mine.where((o) => o['status'] == 'delivered').toList();

        if (filtered.isEmpty) {
          final icon = cancelled
              ? Icons.cancel_outlined
              : active
              ? Icons.inventory_2_outlined
              : Icons.done_all_outlined;
          final message = cancelled
              ? 'No cancelled orders'
              : active
              ? 'No active orders'
              : 'No completed orders';
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  TextLocalized(
                    message,
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: filtered.length,
          itemBuilder: (ctx, i) => _orderCard(filtered[i]),
        );
      },
    );
  }

  // -- Order card --------------------------------------------------------

  Widget _orderCard(Map<String, dynamic> order, {bool demo = false}) {
    final status = order['status']?.toString() ?? 'pending';
    final orderId = demo
        ? order['id'].toString()
        : '#${order['id']?.toString().substring(0, 8).toUpperCase() ?? '--------'}';
    final createdAt = order['created_at'] != null
        ? _formatDate(order['created_at'].toString())
        : 'N/A';
    final total = ((order['total_amount'] ?? order['total'] ?? 0) as num)
        .toDouble();
    final items = (order['items'] ?? order['item_count'] ?? '-').toString();
    final expectedDelivery = order['expected_delivery']?.toString() ?? 'TBD';
    final double progress = demo
        ? (order['progress'] as double? ?? 0.5)
        : _progressFromStatus(status);

    final statusBg = _statusBgColor(status);
    final statusLabel = _statusLabel(status);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: icon + order id + status badge
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: _green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.local_shipping,
                  color: _green,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextLocalized(
                      demo ? 'Order $orderId' : 'Order $orderId',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    TextLocalized(
                      createdAt,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF9E9E9E),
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
                  color: statusBg.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: TextLocalized(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 12,
                    color: statusBg,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Progress
          Row(
            children: [
              const TextLocalized(
                'Order Progress',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              TextLocalized(
                '${(progress * 100).toInt()}%',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: const Color(0xFFE0E0E0),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFF212121),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Items + total
          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 16,
                color: Color(0xFF9E9E9E),
              ),
              const SizedBox(width: 4),
              TextLocalized(
                '$items Items',
                style: const TextStyle(fontSize: 13, color: Color(0xFF666666)),
              ),
              const Spacer(),
              TextLocalized(
                '₹${total.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: _green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Expected delivery
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 14,
                color: Color(0xFF9E9E9E),
              ),
              const SizedBox(width: 4),
              TextLocalized(
                'Expected Delivery: $expectedDelivery',
                style: const TextStyle(fontSize: 12, color: Color(0xFF666666)),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // View Details button
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                final rawId = order['id']?.toString() ?? '';
                final isDemo = demo || rawId.isEmpty || rawId.startsWith('ORD');
                final displayId = demo
                    ? orderId
                    : '#${rawId.substring(0, 8).toUpperCase()}';
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrderDetailScreen(
                      orderId: isDemo ? '' : rawId,
                      displayId: displayId,
                      isDemo: isDemo,
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                side: const BorderSide(color: _green),
              ),
              child: const TextLocalized(
                'View Details',
                style: TextStyle(color: _green, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -- Helpers -----------------------------------------------------------

  Color _statusBgColor(String status) {
    switch (status) {
      case 'sme_approved':
        return const Color(0xFF8E24AA);
      case 'payment_completed':
        return const Color(0xFF00897B);
      case 'admin_approved':
        return const Color(0xFF3949AB);
      case 'supplier_approved':
        return const Color(0xFF6D4C41);
      case 'dispatched':
      case 'shipped':
        return const Color(0xFF1565C0);
      case 'confirmed':
        return const Color(0xFF3949AB);
      case 'pending':
        return const Color(0xFF9E9E9E);
      case 'delivered':
        return _green;
      case 'cancelled':
        return const Color(0xFFD32F2F);
      default:
        return const Color(0xFF9E9E9E);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'sme_approved':
        return 'SME Approved';
      case 'payment_completed':
        return 'Payment Done';
      case 'admin_approved':
        return 'Admin Approved';
      case 'supplier_approved':
        return 'Supplier Approved';
      case 'confirmed':
        return 'Approved';
      case 'dispatched':
      case 'shipped':
        return 'Dispatched';
      case 'pending':
        return 'Pending';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  double _progressFromStatus(String status) {
    switch (status) {
      case 'pending':
        return 0.15;
      case 'sme_approved':
        return 0.30;
      case 'payment_completed':
        return 0.45;
      case 'admin_approved':
        return 0.60;
      case 'supplier_approved':
        return 0.75;
      case 'confirmed':
        return 0.60;
      case 'dispatched':
      case 'shipped':
        return 0.90;
      case 'delivered':
        return 1.0;
      case 'cancelled':
        return 0.0;
      default:
        return 0.1;
    }
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}';
    } catch (_) {
      return iso;
    }
  }
}
