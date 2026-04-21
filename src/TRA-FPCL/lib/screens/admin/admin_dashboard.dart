import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import '../../services/admin_service.dart';
import '../../services/auth_service.dart';
import 'order_approval_screen.dart';
import 'create_bulk_order_screen.dart';
import 'reports_screen.dart';
import 'rae_management_screen.dart';
import 'suppliers_screen.dart';
import 'delivery_partners_screen.dart';
import '../profile/profile_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';
import 'package:tra_fpcl_app/widgets/language_picker_sheet.dart';

/// FPCL Admin Dashboard — Web Portal
///
/// Matches mockscreen:
///   – Solid blue (#2563EB) header "FPCL Admin Dashboard"
///   – 2×2 stat cards (Pending Orders, Approved Today, Active RAEs, Total Orders)
///   – Quick Actions 2×2 grid
///   – Pending Approvals with "View All" → OrderApprovalScreen
///   – District Performance table
///   – Green FAB (menu)
class AdminDashboard extends StatefulWidget {
  final AdminService? adminService;
  final String? adminUid;

  const AdminDashboard({
    super.key,
    this.adminService,
    this.adminUid,
  });

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  late final AdminService _service;
  late final String _uid;

  static const _blue = Color(0xFF2563EB);
  static const _green = Color(0xFF16A34A);

  @override
  void initState() {
    super.initState();
    _service = widget.adminService ?? AdminService();
    String fallbackUid = '';
    if (widget.adminUid == null) {
      try {
        fallbackUid = firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    _uid = widget.adminUid ?? fallbackUid;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatCards(),
                    const SizedBox(height: 20),
                    _buildQuickActions(context),
                    const SizedBox(height: 20),
                    _buildPendingApprovals(context),
                    const SizedBox(height: 20),
                    _buildDistrictPerformance(),
                    const SizedBox(height: 80),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  // --- Header ---------------------------------------------------------------

  Widget _buildHeader() {
    return FutureBuilder<Map<String, String>>(
      future: _service.getAdminProfile(_uid),
      builder: (context, snapshot) {
        return Container(
          width: double.infinity,
          color: _blue,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextLocalized(
                'FPCL Admin Dashboard',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 4),
              TextLocalized(
                'Order Management & Oversight',
                style: TextStyle(color: Colors.white70, fontSize: 14),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- Stat Cards -----------------------------------------------------------

  Widget _buildStatCards() {
    return FutureBuilder<AdminStats>(
      future: _service.getStats(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? const AdminStats();
        final loading = snapshot.connectionState == ConnectionState.waiting;

        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: _statCardsAspectRatio(context),
          children: [
            _statCard(
              iconBg: const Color(0xFFF97316),
              icon: Icons.schedule,
              value: loading ? '–' : '${stats.pendingOrders}',
              label: 'Pending Orders',
            ),
            _statCard(
              iconBg: const Color(0xFF22C55E),
              icon: Icons.check_circle_outline,
              value: loading ? '–' : '${stats.approvedToday}',
              label: 'Approved Today',
            ),
            _statCard(
              iconBg: const Color(0xFF3B82F6),
              icon: Icons.people_outline,
              value: loading ? '–' : '${stats.activeRaes}',
              label: 'Active RAEs',
            ),
            _statCard(
              iconBg: const Color(0xFFA855F7),
              icon: Icons.shopping_bag_outlined,
              value: loading ? '–' : _fmtNumber(stats.totalOrders),
              label: 'Total Orders',
            ),
          ],
        );
      },
    );
  }

  Widget _statCard({
    required Color iconBg,
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                TextLocalized(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF111827),
                  ),
                ),
                TextLocalized(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Quick Actions --------------------------------------------------------

  Widget _buildQuickActions(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TextLocalized(
            'Quick Actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 12),
          // 2×2 grid of action tiles
          Row(
            children: [
              Expanded(
                child: _actionTile(
                  icon: Icons.check_circle_outline,
                  label: 'Approve Orders',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OrderApprovalScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionTile(
                  icon: Icons.bar_chart,
                  label: 'Reports',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReportsScreen()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _actionTile(
                  icon: Icons.people_outline,
                  label: 'RAE Management',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RaeManagementScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionTile(
                  icon: Icons.inventory_2_outlined,
                  label: 'Suppliers',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SuppliersScreen()),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _actionTile(
                  icon: Icons.playlist_add_check,
                  label: 'Create Bulk Order',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CreateBulkOrderScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _actionTile(
                  icon: Icons.local_shipping_outlined,
                  label: 'Delivery Partners',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const DeliveryPartnersScreen(),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _actionTile(
            icon: Icons.person_add_alt_1,
            label: 'Onboard Team Members',
            onTap: () => _showOnboardUserDialog(context),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: const Color(0xFF374151)),
            const SizedBox(height: 6),
            TextLocalized(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: Color(0xFF374151)),
            ),
          ],
        ),
      ),
    );
  }

  // --- Pending Approvals ----------------------------------------------------

  Widget _buildPendingApprovals(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: TextLocalized(
                'Pending Approvals',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OrderApprovalScreen(),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF111827),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const TextLocalized(
                      'View All',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder<List<OrderSummary>>(
          future: _service.getPendingOrders(limit: 5),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            final orders = snapshot.data ?? [];
            if (orders.isEmpty) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(24),
                child: const Center(
                  child: TextLocalized(
                    'No pending orders',
                    style: TextStyle(color: Color(0xFF6B7280)),
                  ),
                ),
              );
            }
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: orders.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final order = entry.value;
                  return _pendingApprovalRow(
                    context,
                    order,
                    isLast: idx == orders.length - 1,
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _pendingApprovalRow(
    BuildContext context,
    OrderSummary order, {
    required bool isLast,
  }) {
    return Column(
      children: [
        Container(
          color: const Color(0xFFFFFBF5),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextLocalized(
                          order.displayId,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827),
                          ),
                        ),
                        TextLocalized(
                          order.raeName,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF374151),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      TextLocalized(
                        '₹${order.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                      TextLocalized(
                        '${order.itemCount} items',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton(
                      onPressed: () => _handleApproveDashboard(order),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline, size: 16),
                            SizedBox(width: 6),
                            TextLocalized(
                              'Approve',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: () => _handleRejectDashboard(order),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF374151),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        side: const BorderSide(color: Color(0xFFD1D5DB)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.cancel_outlined, size: 16),
                            SizedBox(width: 6),
                            TextLocalized(
                              'Reject',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        if (!isLast) const Divider(height: 1, color: Color(0xFFE5E7EB)),
      ],
    );
  }

  void _handleApproveDashboard(OrderSummary order) async {
    try {
      final adminName =
          firebase_auth.FirebaseAuth.instance.currentUser?.displayName ??
          firebase_auth.FirebaseAuth.instance.currentUser?.phoneNumber ??
          'Admin User';
      await _service.approveOrder(order.id, adminName);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('${order.displayId} approved'),
            backgroundColor: _green,
          ),
        );
        setState(() {});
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

  void _handleRejectDashboard(OrderSummary order) async {
    try {
      await _service.rejectOrder(order.id, '');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: TextLocalized('${order.displayId} rejected')),
        );
        setState(() {});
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

  // --- District Performance --------------------------------------------------

  Widget _buildDistrictPerformance() {
    return FutureBuilder<List<DistrictStat>>(
      future: _service.getDistrictPerformance(),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? [];

        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.trending_up, size: 18, color: Color(0xFF374151)),
                  SizedBox(width: 8),
                  TextLocalized(
                    'District Performance',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF111827),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (stats.isEmpty)
                const TextLocalized(
                  'No data available',
                  style: TextStyle(color: Color(0xFF6B7280)),
                )
              else
                ...stats.map((s) => _districtRow(s)),
            ],
          ),
        );
      },
    );
  }

  Widget _districtRow(DistrictStat stat) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: TextLocalized(
              stat.district,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: Color(0xFF374151)),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: TextLocalized(
              '${stat.orderCount} orders',
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF111827),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- FAB ------------------------------------------------------------------

  Widget _buildFab(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: _green,
      foregroundColor: Colors.white,
      onPressed: () => _showFabMenu(context),
      child: const Icon(Icons.menu, size: 26),
    );
  }

  void _showFabMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.82,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.check_circle_outline,
                      color: _green,
                    ),
                    title: const TextLocalized('Approve Orders'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const OrderApprovalScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.playlist_add_check, color: _blue),
                    title: const TextLocalized('Create Bulk Order'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const CreateBulkOrderScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.bar_chart),
                    title: const TextLocalized('Reports'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ReportsScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.people_outline),
                    title: const TextLocalized('RAE Management'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RaeManagementScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: const TextLocalized('Delivery Partners'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const DeliveryPartnersScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_add_alt_1_outlined),
                    title: const TextLocalized('Onboard Team Members'),
                    onTap: () {
                      Navigator.pop(context);
                      _showOnboardUserDialog(context);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.manage_accounts_outlined),
                    title: const TextLocalized('My Profile'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ProfileScreen(showSync: false),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.language_outlined),
                    title: const TextLocalized('Language'),
                    onTap: () {
                      Navigator.pop(context);
                      showLanguagePickerSheet(context);
                    },
                  ),
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.logout, color: Colors.red),
                    title: const TextLocalized(
                      'Sign Out',
                      style: TextStyle(color: Colors.red),
                    ),
                    onTap: () async {
                      await _quickSignOut(context);
                    },
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _quickSignOut(BuildContext context) async {
    try {
      Navigator.of(context, rootNavigator: true).popUntil(
        (route) => route.isFirst,
      );
      await AuthService().signOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(
          content: TextLocalized('Failed to sign out: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _showOnboardUserDialog(BuildContext context) async {
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _OnboardUserDialog(
        service: _service,
        adminUid: _uid,
      ),
    );

    if (!mounted || result == null) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result),
        backgroundColor: _green,
      ),
    );
  }

  // --- Helpers ------------------------------------------------------------

  String _fmtNumber(int n) {
    if (n >= 1000) {
      final s = n.toString();
      final thousands = s.substring(0, s.length - 3);
      final rest = s.substring(s.length - 3);
      return '$thousands,$rest';
    }
    return '$n';
  }

  double _statCardsAspectRatio(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    if (textScale >= 1.3) return 2.0;
    if (textScale >= 1.15) return 2.2;
    return 2.45;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Onboard User Dialog — extracted StatefulWidget to avoid InheritedWidget
// dependency-lifecycle issues that occur inside StatefulBuilder dialogs.
// ─────────────────────────────────────────────────────────────────────────────

class _OnboardUserDialog extends StatefulWidget {
  const _OnboardUserDialog({
    required this.service,
    required this.adminUid,
  });

  final AdminService service;
  final String adminUid;

  @override
  State<_OnboardUserDialog> createState() => _OnboardUserDialogState();
}

class _OnboardUserDialogState extends State<_OnboardUserDialog> {
  static const _blue = Color(0xFF2563EB);

  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  String _selectedRole = 'SME';
  bool _submitting = false;

  static const _roleLabels = {
    'RAE': 'Rural Agripreneur (RAE)',
    'SME': 'SME / District Advisor',
    'SUPPLIER': 'Input Supplier',
    'DELIVERY_PARTNER': 'Delivery Partner',
    'ADMIN': 'FPCL Admin',
  };

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _districtCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.adminUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Admin session missing. Sign in again.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.service.onboardRoleUser(
        adminUid: widget.adminUid,
        role: _selectedRole,
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        district: _districtCtrl.text.trim(),
        email: _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
      );

      if (!mounted) return;
      final successMessage =
          '${_roleLabels[_selectedRole]} onboarded successfully';
      Navigator.of(context, rootNavigator: true).pop(successMessage);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to onboard user: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const TextLocalized('Onboard Team Member'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedRole,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Role',
                  border: OutlineInputBorder(),
                ),
                items: _roleLabels.entries
                    .map(
                      (entry) => DropdownMenuItem<String>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: _submitting
                    ? null
                    : (value) {
                        if (value == null) return;
                        setState(() => _selectedRole = value);
                      },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Name is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Phone number is required';
                  }
                  if (value.trim().length < 10) {
                    return 'Enter a valid phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _districtCtrl,
                decoration: const InputDecoration(
                  labelText: 'District *',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'District is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (Optional)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  if (email.isEmpty) {
                    return null;
                  }
                  final isValid = RegExp(
                    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                  ).hasMatch(email);
                  if (!isValid) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context, rootNavigator: true).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
          ),
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Onboard'),
        ),
      ],
    );
  }
}
