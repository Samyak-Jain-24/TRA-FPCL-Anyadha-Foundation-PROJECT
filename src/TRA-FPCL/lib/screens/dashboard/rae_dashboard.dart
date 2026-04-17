import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../catalog/product_catalog_screen.dart';
import '../catalog/shopping_cart_screen.dart';
import '../rae/track_orders_screen.dart';
import '../rae/earnings_screen.dart';
import '../rae/request_advisory_screen.dart';
import '../rae/farmer_list_screen.dart';
import '../rae/rae_advisories_screen.dart';
import '../chat/chat_screen.dart';
import '../rae/live_tracking_screen.dart';
import '../profile/profile_screen.dart';
import '../../services/auth_service.dart';
import '../../services/farmer_service.dart';
import '../../services/advisory_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';
import 'package:tra_fpcl_app/widgets/language_picker_sheet.dart';

class RAEDashboard extends StatefulWidget {
  final Stream<List<Map<String, dynamic>>>? ordersStream;
  final Stream<List<Map<String, dynamic>>>? conversationsStream;
  final Stream<List<Map<String, dynamic>>>? notificationsStream;
  final FarmerService? farmerService;
  final AdvisoryService? advisoryService;
  final String? raeUid;
  final Map<String, dynamic>? initialProfileData;

  const RAEDashboard({
    super.key,
    this.ordersStream,
    this.conversationsStream,
    this.notificationsStream,
    this.farmerService,
    this.advisoryService,
    this.raeUid,
    this.initialProfileData,
  });

  @override
  State<RAEDashboard> createState() => _RAEDashboardState();
}

class _RAEDashboardState extends State<RAEDashboard> {
  static const _green = Color(0xFF2E9B33);
  static const Set<String> _activeOrderStatuses = {
    'pending',
    'confirmed',
    'sme_approved',
    'payment_completed',
    'admin_approved',
    'supplier_approved',
    'dispatched',
    'shipped',
  };

  late final Stream<List<Map<String, dynamic>>> _ordersStream;
  late final Stream<List<Map<String, dynamic>>> _conversationsStream;
  late final Stream<List<Map<String, dynamic>>> _notificationsStream;
  late final FarmerService _farmerService;
  late final AdvisoryService _advisoryService;
  late final String _raeUid;

  String _raeName = 'RAE User';
  bool _fabOpen = false;

  // Cache last non-empty snapshots so sections don't vanish during
  // transient Supabase stream reconnections that emit an empty list.
  List<Map<String, dynamic>> _lastOrders = [];
  List<Map<String, dynamic>> _lastConversations = [];

  @override
  void initState() {
    super.initState();
    _farmerService = widget.farmerService ?? FarmerService();
    _advisoryService = widget.advisoryService ?? AdvisoryService();

    if (widget.ordersStream != null) {
      _ordersStream = widget.ordersStream!;
    } else {
      _ordersStream = Supabase.instance.client.from('orders').stream(primaryKey: ['id']);
    }

    if (widget.conversationsStream != null) {
      _conversationsStream = widget.conversationsStream!;
    } else {
      _conversationsStream = Supabase.instance.client.from('conversations').stream(primaryKey: ['id']);
    }

    if (widget.notificationsStream != null) {
      _notificationsStream = widget.notificationsStream!;
    } else {
      _notificationsStream = Supabase.instance.client.from('notifications').stream(primaryKey: ['id']);
    }

    if (widget.initialProfileData != null) {
      _raeName = widget.initialProfileData!['name'] ?? 'RAE User';
    }

    String fallbackUid = '';
    if (widget.raeUid == null) {
      try {
        fallbackUid = firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    _raeUid = widget.raeUid ?? fallbackUid;

    if (widget.initialProfileData == null && _raeUid.isNotEmpty) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    try {
      final _supabase = Supabase.instance.client;
      final row = await _supabase
          .from('profiles')
          .select('name')
          .eq('uid', _raeUid)
          .maybeSingle();
      if (row != null && mounted) {
        setState(() => _raeName = row['name']?.toString() ?? 'RAE User');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                children: [
                  _buildHeader(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _buildActionsGrid(context),
                        const SizedBox(height: 20),
                        _buildDispatchedOtpSection(),
                        const SizedBox(height: 20),
                        _buildMyFarmersSection(),
                        const SizedBox(height: 20),
                        _buildMyConversationsSection(),
                        const SizedBox(height: 20),
                        _buildRecentAlerts(),
                        const SizedBox(height: 20),
                        _buildDistrictAdvisoriesSection(),
                        const SizedBox(height: 20),
                        _buildQuickActionsRow(context),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_fabOpen)
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => setState(() => _fabOpen = false),
                  child: Container(color: Colors.black26),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  // -- Header --------------------------------------------------------------

  Widget _buildHeader() {
    final uid = _raeUid;
    return Container(
      color: _green,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _showDrawer(context),
                  child: const Icon(Icons.menu, color: Colors.white, size: 26),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        'RAE Dashboard',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                Stack(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.notifications_outlined,
                        color: Colors.white,
                        size: 26,
                      ),
                      onPressed: () =>
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: TextLocalized(
                                'Notifications – coming soon',
                              ),
                            ),
                          ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(
                    Icons.person_outline,
                    color: Colors.white,
                    size: 26,
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextLocalized(
                'Welcome, $_raeName',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ),
          const SizedBox(height: 16),
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _ordersStream,
            builder: (context, snapshot) {
              final all = snapshot.data ?? [];
              final mine = all.where((o) => o['rae_uid'] == uid).toList();
              final active = mine
                  .where((o) => _isActiveOrderStatus(o['status']?.toString()))
                  .length;
              final totalAmt = mine.fold<double>(
                0,
                (s, o) =>
                    s +
                    ((o['total_amount'] ?? o['total'] ?? 0) as num).toDouble(),
              );
              final total = mine.length;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _headerStat('$active', 'Active Orders'),
                    const SizedBox(width: 8),
                    _headerStat('₹${_fmt(totalAmt)}', 'This Month'),
                    const SizedBox(width: 8),
                    _headerStat('$total', 'Total Orders'),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _headerStat(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            TextLocalized(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            TextLocalized(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  // -- Action grid --------------------------------------------------------

  Widget _buildActionsGrid(BuildContext context) {
    final uid = _raeUid;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        final all = snapshot.data ?? [];
        final mine = all.where((o) => o['rae_uid'] == uid).toList();
        final activeCount = mine
            .where((o) => _isActiveOrderStatus(o['status']?.toString()))
            .length;

        final actions = [
          {
            'title': 'Order Inputs',
            'subtitle': 'Browse & order products',
            'icon': Icons.shopping_bag_outlined,
            'color': const Color(0xFF1565C0),
            'badge': null as String?,
          },
          {
            'title': 'Track Orders',
            'subtitle': 'View order status',
            'icon': Icons.inventory_2_outlined,
            'color': _green,
            'badge': activeCount > 0 ? '$activeCount' : null as String?,
          },
          {
            'title': 'Advisory',
            'subtitle': 'Chat with SME',
            'icon': Icons.chat_bubble_outline,
            'color': const Color(0xFF7B1FA2),
            'badge': null as String?,
          },
          {
            'title': 'Earnings',
            'subtitle': 'View commissions',
            'icon': Icons.trending_up,
            'color': const Color(0xFFF57C00),
            'badge': null as String?,
          },
        ];

        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.05,
          children: actions.map((a) {
            return _actionCard(
              context,
              title: a['title'] as String,
              subtitle: a['subtitle'] as String,
              icon: a['icon'] as IconData,
              color: a['color'] as Color,
              badge: a['badge'] as String?,
              onTap: () {
                final t = a['title'] as String;
                if (t == 'Order Inputs') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProductCatalogScreen(),
                    ),
                  );
                } else if (t == 'Track Orders') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TrackOrdersScreen(),
                    ),
                  );
                } else if (t == 'Advisory') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RequestAdvisoryScreen(),
                    ),
                  );
                } else if (t == 'Earnings') {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const EarningsScreen()),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: TextLocalized('$t – coming soon')),
                  );
                }
              },
            );
          }).toList(),
        );
      },
    );
  }

  Widget _actionCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    String? badge,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 28),
                ),
                if (badge != null)
                  Positioned(
                    top: -4,
                    right: -4,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      child: TextLocalized(
                        badge,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextLocalized(
              title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 2),
            TextLocalized(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF9E9E9E)),
            ),
          ],
        ),
      ),
    );
  }

  // -- My Farmers section ------------------------------------------------

  Widget _buildMyFarmersSection() {
    final uid = _raeUid;
    debugPrint('🏠 RAE Dashboard: Building My Farmers section for UID: $uid');
    return StreamBuilder<List<Farmer>>(
      stream: _farmerService.farmersStream(uid),
      builder: (context, snapshot) {
        // Show loading state
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        // Show error state
        if (snapshot.hasError) {
          debugPrint('❌ My Farmers StreamBuilder error: ${snapshot.error}');
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 32),
                const SizedBox(height: 8),
                TextLocalized(
                  'Error loading farmers: ${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          );
        }

        final farmers = snapshot.data ?? [];
        debugPrint('📊 My Farmers: Displaying ${farmers.length} farmers');

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Row(
                  children: [
                    Icon(Icons.people, size: 18, color: Color(0xFF2E9B33)),
                    SizedBox(width: 8),
                    TextLocalized(
                      'My Farmers',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FarmerListScreen()),
                  ),
                  child: const TextLocalized(
                    'View All',
                    style: TextStyle(fontSize: 13, color: Color(0xFF2E9B33)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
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
                children: [
                  // Stats row
                  Row(
                    children: [
                      _farmerStatChip('${farmers.length}', 'Registered'),
                      const SizedBox(width: 12),
                      _farmerStatChip(
                        '${farmers.map((f) => f.village).toSet().length}',
                        'Villages',
                      ),
                      const SizedBox(width: 12),
                      _farmerStatChip(
                        farmers
                            .fold<double>(0, (s, f) => s + f.totalLandArea)
                            .toStringAsFixed(0),
                        'Acres',
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Recent farmers or register CTA
                  if (farmers.isEmpty)
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FarmerListScreen(),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: _green.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _green.withValues(alpha: 0.3)),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_add, color: Color(0xFF2E9B33)),
                            SizedBox(width: 8),
                            TextLocalized(
                              'Register Your First Farmer',
                              style: TextStyle(
                                color: Color(0xFF2E9B33),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...farmers
                        .take(3)
                        .map(
                          (f) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor: _green.withValues(alpha: 0.12),
                                  child: TextLocalized(
                                    f.name.isNotEmpty ? f.name[0] : '?',
                                    style: TextStyle(
                                      color: _green,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      TextLocalized(
                                        f.name,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      TextLocalized(
                                        '${f.village} • ${f.cropTypesString} • ${f.totalLandArea.toStringAsFixed(1)} acres',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey[500],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _farmerStatChip(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          TextLocalized(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          TextLocalized(
            label,
            style: TextStyle(fontSize: 11, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  // -- My Advisory Conversations -----------------------------------------

  Widget _buildMyConversationsSection() {
    final uid = _raeUid;

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _conversationsStream,
      builder: (context, snapshot) {
        // Filter and sort raw rows
        List<Map<String, dynamic>> filtered;
        final raw = snapshot.data;
        if (raw != null && raw.isNotEmpty) {
          filtered = raw.where((r) {
            return r['rae_uid'] == uid &&
                r['status'] != null &&
                (r['status'] == 'active' || r['status'] == 'pending');
          }).toList();

          filtered.sort((a, b) {
            final dateA =
                DateTime.tryParse(a['last_message_at']?.toString() ?? '') ??
                DateTime(2000);
            final dateB =
                DateTime.tryParse(b['last_message_at']?.toString() ?? '') ??
                DateTime(2000);
            return dateB.compareTo(dateA);
          });

          // Update cache only when the filtered result is non-empty to avoid
          // vanishing during transient Supabase reconnection empty emissions.
          if (filtered.isNotEmpty) {
            _lastConversations = filtered;
          }
        }

        final conversations = _lastConversations;

        if (conversations.isEmpty) {
          return const SizedBox.shrink(); // Hide when genuinely no conversations
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section header
            const Row(
              children: [
                Icon(
                  Icons.chat_bubble_outline,
                  size: 18,
                  color: Color(0xFF7B1FA2),
                ),
                SizedBox(width: 8),
                TextLocalized(
                  'My Advisory Conversations',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Conversations list
            Container(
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
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Column(
                  children: conversations.map((convo) {
                    return _buildConversationTile(convo);
                  }).toList(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildConversationTile(Map<String, dynamic> convo) {
    final status = convo['status']?.toString() ?? 'pending';
    final isPending = status == 'pending';
    final lastMessage = convo['last_message']?.toString() ?? '';
    final lastMessageAt =
        DateTime.tryParse(convo['last_message_at']?.toString() ?? '') ??
        DateTime.now();
    final timeStr = _formatConversationTime(lastMessageAt);

    // For pending, show status message
    final displayTitle = isPending
        ? 'Waiting for SME to accept...'
        : 'Advisory with SME';
    final displayMessage = isPending ? lastMessage : lastMessage;

    return InkWell(
      onTap: () {
        if (isPending) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: TextLocalized(
                'Waiting for an SME to accept your request...',
              ),
              backgroundColor: Colors.orange,
            ),
          );
          return;
        }

        // Navigate to chat screen
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              conversationId: convo['id']?.toString() ?? '',
              raeName: convo['rae_name']?.toString() ?? '',
              raeCode: convo['rae_code']?.toString() ?? '',
              raeUid: convo['rae_uid']?.toString() ?? '',
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isPending ? Colors.orange.shade50 : Colors.white,
          border: Border(
            left: BorderSide(
              color: isPending ? Colors.orange : const Color(0xFF7B1FA2),
              width: 4,
            ),
            bottom: BorderSide(color: Colors.grey[100]!, width: 1),
          ),
        ),
        child: Row(
          children: [
            // Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: isPending
                    ? Colors.orange.shade100
                    : const Color(0xFF7B1FA2).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isPending ? Icons.pending : Icons.chat,
                color: isPending ? Colors.orange : const Color(0xFF7B1FA2),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: TextLocalized(
                          displayTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: isPending
                                ? Colors.orange.shade800
                                : Colors.black87,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isPending) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const TextLocalized(
                            'PENDING',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextLocalized(
                    displayMessage,
                    style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  TextLocalized(
                    timeStr,
                    style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                  ),
                ],
              ),
            ),

            // Arrow
            Icon(Icons.chevron_right, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  String _formatConversationTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);

    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';

    return '${date.day}/${date.month}/${date.year}';
  }

  // -- Dispatched Orders OTP Section ----------------------------------------

  Widget _buildDispatchedOtpSection() {
    final uid = _raeUid;
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        // Update cache only when stream emits a non-empty list to avoid
        // vanishing during transient Supabase reconnection empty emissions.
        final raw = snapshot.data;
        if (raw != null && raw.isNotEmpty) {
          _lastOrders = raw;
        }
        final all = _lastOrders;
        // Only show dispatched orders for this RAE that still have a delivery_otp
        final dispatched = all
            .where(
              (o) =>
                  o['rae_uid'] == uid &&
                  o['status'] == 'dispatched' &&
                  o['delivery_otp'] != null &&
                  o['delivery_otp'].toString().isNotEmpty,
            )
            .toList();

        if (dispatched.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(
                  Icons.local_shipping_outlined,
                  size: 18,
                  color: Color(0xFFE65100),
                ),
                SizedBox(width: 8),
                TextLocalized(
                  'Share OTP with Delivery Partner',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...dispatched.map((order) => _otpCard(order)),
          ],
        );
      },
    );
  }

  Widget _otpCard(Map<String, dynamic> order) {
    final orderId = order['id']?.toString() ?? '';
    final displayId = orderId.length >= 6
        ? 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}'
        : 'ORDER';
    final otp = order['delivery_otp']?.toString() ?? '';
    final amount = (order['total_amount'] as num?)?.toDouble() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE65100), Color(0xFFF57C00)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE65100).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.local_shipping_outlined,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              TextLocalized(
                '$displayId — In Transit',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              TextLocalized(
                '₹${amount >= 1000 ? '${(amount / 1000).toStringAsFixed(1)}K' : amount.toStringAsFixed(0)}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const TextLocalized(
            'Share this OTP with your delivery partner:',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 8),
          // OTP display
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.white30),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextLocalized(
                  otp,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 10,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: otp));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: TextLocalized('OTP copied to clipboard'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.copy,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          const TextLocalized(
            'The delivery partner must enter this OTP to confirm delivery',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 11),
          ),
          // Live tracking button — shown only when delivery partner has started trip
          if (orderId.isNotEmpty)
            FutureBuilder<bool>(
              future: _hasActiveTrackingSession(orderId),
              builder: (ctx, snap) {
                final isActive = snap.data == true;
                if (!isActive) return const SizedBox.shrink();
                return Column(
                  children: [
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                LiveTrackingScreen(orderId: orderId),
                          ),
                        ),
                        icon: const Icon(Icons.location_on, size: 18),
                        label: const TextLocalized('Live Track Delivery Partner'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFE65100),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Future<bool> _hasActiveTrackingSession(String orderId) async {
    try {
      final row = await Supabase.instance.client
          .from('delivery_tracking_sessions')
          .select('id')
          .eq('order_id', orderId)
          .eq('status', 'in_transit')
          .limit(1)
          .maybeSingle();
      return row != null;
    } catch (_) {
      return false;
    }
  }

  // -- Recent Alerts -----------------------------------------------------

  Widget _buildRecentAlerts() {
    final uid = _raeUid;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const TextLocalized(
              'Recent Alerts',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            Row(
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  size: 18,
                  color: Color(0xFF9E9E9E),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () {},
                  child: const TextLocalized(
                    'View All',
                    style: TextStyle(fontSize: 13, color: Color(0xFF2E9B33)),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<List<Map<String, dynamic>>>(
          stream: _notificationsStream,
          builder: (context, snapshot) {
            final all = snapshot.data ?? [];
            final mine = all.where((n) => n['user_uid'] == uid).toList()
              ..sort((a, b) {
                final da =
                    DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
                final db =
                    DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
                return db.compareTo(da);
              });
            final items = mine.isEmpty
                ? [
                    {'message': 'Order #1234 has been approved'},
                    {'message': 'New advisory message from District SME'},
                    {'message': 'Payment received for Order #1230'},
                  ]
                : mine.take(3).toList();
            return Column(
              children: items
                  .map(
                    (n) => _alertRow(
                      n['message']?.toString() ??
                          n['title']?.toString() ??
                          'Notification',
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _alertRow(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFF1565C0),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextLocalized(
              message,
              style: const TextStyle(fontSize: 13, color: Color(0xFF333333)),
            ),
          ),
        ],
      ),
    );
  }

  // -- District Advisories ---------------------------------------------

  Widget _buildDistrictAdvisoriesSection() {
    final uid = _raeUid;
    final fallbackDistrict = widget.initialProfileData?['district'];

    return FutureBuilder<Map<String, dynamic>?>(
      future: fallbackDistrict != null
          ? Future.value({'district': fallbackDistrict})
          : Supabase.instance.client
              .from('profiles')
              .select('district')
              .eq('uid', uid)
              .maybeSingle(),
      builder: (context, profileSnap) {
        final district = profileSnap.data?['district']?.toString() ?? '';
        if (district.isEmpty) return const SizedBox.shrink();

        return StreamBuilder<List<Advisory>>(
          stream: _advisoryService.advisoriesForDistrictStream(district),
          builder: (context, snapshot) {
            final advisories = snapshot.data ?? [];
            if (advisories.isEmpty) return const SizedBox.shrink();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.campaign,
                          size: 18,
                          color: Color(0xFF7B1FA2),
                        ),
                        SizedBox(width: 8),
                        TextLocalized(
                          'District Advisories',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const RaeAdvisoriesScreen(),
                        ),
                      ),
                      child: const TextLocalized(
                        'View All',
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF2E9B33),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ...advisories.take(3).map((a) {
                  final diff = DateTime.now().difference(a.createdAt);
                  String timeStr;
                  if (diff.inMinutes < 60) {
                    timeStr = '${diff.inMinutes}m ago';
                  } else if (diff.inHours < 24) {
                    timeStr = '${diff.inHours}h ago';
                  } else if (diff.inDays < 7) {
                    timeStr = '${diff.inDays}d ago';
                  } else {
                    timeStr =
                        '${a.createdAt.day}/${a.createdAt.month}/${a.createdAt.year}';
                  }
                  return GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RaeAdvisoriesScreen(),
                      ),
                    ),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: const Border(
                          left: BorderSide(color: Color(0xFF7B1FA2), width: 4),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextLocalized(
                                  a.title,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextLocalized(
                                timeStr,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[400],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextLocalized(
                            a.content,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            );
          },
        );
      },
    );
  }

  // -- Quick Actions row -------------------------------------------------

  Widget _buildQuickActionsRow(BuildContext context) {
    return Container(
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
          const TextLocalized(
            'Quick Actions',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.add_shopping_cart, size: 18),
                  label: const TextLocalized('New Order'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ProductCatalogScreen(),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.shopping_cart_outlined, size: 18),
                  label: const TextLocalized('View Cart'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ShoppingCartScreen(),
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // -- FAB ----------------------------------------------------------------

  Widget _buildFab(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (_fabOpen) ...[
          _fabOption(context, Icons.add_shopping_cart, 'New Order', () {
            setState(() => _fabOpen = false);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProductCatalogScreen()),
            );
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.inventory_2_outlined, 'Track Orders', () {
            setState(() => _fabOpen = false);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TrackOrdersScreen()),
            );
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.trending_up, 'Earnings', () {
            setState(() => _fabOpen = false);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EarningsScreen()),
            );
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.people, 'My Farmers', () {
            setState(() => _fabOpen = false);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const FarmerListScreen()),
            );
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.manage_accounts_outlined, 'My Profile', () {
            setState(() => _fabOpen = false);
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.language_outlined, 'Language', () {
            setState(() => _fabOpen = false);
            showLanguagePickerSheet(context);
          }),
          const SizedBox(height: 8),
          _fabOption(context, Icons.logout, 'Sign Out', () async {
            setState(() => _fabOpen = false);
            await AuthService().signOut();
          }),
          const SizedBox(height: 8),
        ],
        FloatingActionButton(
          onPressed: () => setState(() => _fabOpen = !_fabOpen),
          backgroundColor: _green,
          child: Icon(_fabOpen ? Icons.close : Icons.menu, color: Colors.white),
        ),
      ],
    );
  }

  Widget _fabOption(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: _green),
            const SizedBox(width: 8),
            TextLocalized(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _showDrawer(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: TextLocalized(_raeName),
              subtitle: const TextLocalized('Rural Agripreneur Executive'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.manage_accounts_outlined),
              title: const TextLocalized('My Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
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
                Navigator.pop(context);
                await AuthService().signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  String _fmt(double v) {
    if (v >= 100000) return '${(v / 100000).toStringAsFixed(1)}L';
    if (v >= 1000) return '${(v / 1000).toStringAsFixed(1)}K';
    return v.toStringAsFixed(0);
  }

  bool _isActiveOrderStatus(String? status) =>
      status != null && _activeOrderStatuses.contains(status);
}
