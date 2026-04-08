import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import '../../services/auth_service.dart';
import '../../services/fcm_sender_service.dart';
import '../../../services/sme_service.dart';
import '../profile/profile_screen.dart';
import '../chat/chat_screen.dart';
import '../sme/sme_advisories_screen.dart';
import '../sme/sme_my_raes_screen.dart';
import '../sme/onboard_rae_screen.dart';
import '../sme/sme_order_approval_screen.dart';
import '../../services/advisory_service.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';
import 'package:tra_fpcl_app/widgets/language_picker_sheet.dart';

/// SME District Advisor Dashboard
///
/// Matches the Figma wireframe exactly:
///   - Full-bleed purple gradient header (no standard AppBar)
///   - 2×2 stat cards grid
///   - Active Conversations (realtime stream)
///   - Recent Issues & Complaints (realtime stream)
///   - District Performance Overview
///   - My Activity Log
///   - Dark-green FAB (sign-out / navigation)
class SMEDashboard extends StatefulWidget {
  final SmeService? smeService;
  final String? smeUid;
  final AdvisoryService? advisoryService;

  const SMEDashboard({
    super.key,
    this.smeService,
    this.smeUid,
    this.advisoryService,
  });

  @override
  State<SMEDashboard> createState() => _SMEDashboardState();
}

class _SMEDashboardState extends State<SMEDashboard> {
  late final SmeService _smeService;
  late final String _smeUid;
  late final AdvisoryService _advisoryService;

  @override
  void initState() {
    super.initState();
    _smeService = widget.smeService ?? SmeService();
    _advisoryService = widget.advisoryService ?? AdvisoryService();
    String fallbackUid = '';
    if (widget.smeUid == null) {
      try {
        fallbackUid = firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    _smeUid = widget.smeUid ?? fallbackUid;
  }

  // -----------------------------------------------------------------
  // Colour palette (matches wireframe)
  // -----------------------------------------------------------------
  static const _purpleDeep = Color(0xFF7B2FDC);
  static const _purpleMid = Color(0xFF5B1FA8);
  static const _greenFab = Color(0xFF1B8C4E);

  String get smeUid => _smeUid;

  // -----------------------------------------------------------------
  // Build
  // -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // -- Purple header --------------------------------------
              _buildHeader(),

              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // -- Stat cards grid ----------------------------
                    _buildStatCardsGrid(),

                    const SizedBox(height: 20),

                    // -- Pending Order Approvals --------------------
                    _buildPendingOrdersSection(),

                    const SizedBox(height: 20),

                    // -- My RAEs ------------------------------------
                    _buildMyRaesSection(),

                    const SizedBox(height: 20),

                    // -- Pending Advisory Requests ------------------
                    _buildPendingRequestsSection(),

                    const SizedBox(height: 20),

                    // -- Active Conversations -----------------------
                    _buildConversationsSection(),

                    const SizedBox(height: 20),

                    // -- Recent Issues & Complaints -----------------
                    _buildIssuesSection(),

                    const SizedBox(height: 20),

                    // -- District Performance Overview --------------
                    _buildDistrictPerformanceSection(),

                    const SizedBox(height: 20),

                    // -- My Activity Log ----------------------------
                    _buildActivityLogSection(),

                    const SizedBox(height: 20),

                    // -- My Advisories ------------------------------
                    _buildAdvisoriesSection(),

                    // Bottom padding so FAB doesn't cover last card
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

  // -----------------------------------------------------------------
  // Header
  // -----------------------------------------------------------------

  Widget _buildHeader() {
    return FutureBuilder<Map<String, String>>(
      future: _smeService.getSmeProfile(_smeUid),
      builder: (context, snapshot) {
        final name = snapshot.data?['name'] ?? 'District Advisor';
        final district = snapshot.data?['district'] ?? 'Hyderabad';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [_purpleDeep, _purpleMid],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title + subtitle
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TextLocalized(
                      'District Advisor Portal',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextLocalized(
                      '$name - $district',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),

              // Notification bell with red dot badge
              Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.notifications_outlined,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: TextLocalized('Notifications – Coming Soon'),
                        ),
                      );
                    },
                  ),
                  // Red dot
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: _purpleDeep, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // -----------------------------------------------------------------
  // Stat Cards Grid
  // -----------------------------------------------------------------

  Widget _buildStatCardsGrid() {
    return FutureBuilder<SmeDashboardStats>(
      future: _smeService.getDashboardStats(_smeUid),
      builder: (context, snapshot) {
        final stats = snapshot.data ?? const SmeDashboardStats();
        final loading = snapshot.connectionState == ConnectionState.waiting;

        final cards = [
          _StatCardData(
            count: stats.activeRaes,
            label: 'Active RAEs',
            icon: Icons.people_outline,
            color: const Color(0xFF2F8AE0),
          ),
          _StatCardData(
            count: stats.openChats,
            label: 'Open Chats',
            icon: Icons.chat_bubble_outline,
            color: const Color(0xFF27AE60),
          ),
          _StatCardData(
            count: stats.resolvedIssues,
            label: 'Resolved Issues',
            icon: Icons.description_outlined,
            color: _purpleDeep,
          ),
          _StatCardData(
            count: stats.districtOrders,
            label: 'District Orders',
            icon: Icons.trending_up,
            color: const Color(0xFFE67E22),
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.15,
          ),
          itemCount: cards.length,
          itemBuilder: (context, index) =>
              _buildStatCard(cards[index], loading),
        );
      },
    );
  }

  Widget _buildStatCard(_StatCardData data, bool loading) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Icon box
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(data.icon, color: data.color, size: 22),
          ),
          // Count
          loading
              ? SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: data.color,
                  ),
                )
              : TextLocalized(
                  '${data.count}',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
          // Label
          TextLocalized(
            data.label,
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------
  // Pending Order Approvals Section
  // -----------------------------------------------------------------

  Widget _buildPendingOrdersSection() {
    return FutureBuilder<Map<String, dynamic>>(
      future: _smeService.getSmeProfile(_smeUid),
      builder: (context, profileSnap) {
        if (!profileSnap.hasData) {
          return const SizedBox.shrink();
        }

        final district = profileSnap.data?['district'] ?? '';

        return FutureBuilder<int>(
          future: _smeService.getPendingOrdersCount(district),
          builder: (context, countSnap) {
            final count = countSnap.data ?? 0;

            if (count == 0) {
              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SmeOrderApprovalScreen(),
                      ),
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.pending_actions,
                            size: 24,
                            color: Color(0xFF6B7280),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextLocalized(
                                  'Order Approvals',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF111827),
                                  ),
                                ),
                                SizedBox(height: 2),
                                TextLocalized(
                                  'No pending orders right now. Tap to open approvals.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8),
                          Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: Color(0xFF6B7280),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF9800), Color(0xFFF57C00)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmeOrderApprovalScreen(),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.pending_actions,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const TextLocalized(
                                'Orders Pending Approval',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              TextLocalized(
                                '$count order${count > 1 ? "s" : ""} from $district district',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: TextLocalized(
                            '$count',
                            style: const TextStyle(
                              color: Color(0xFFFF9800),
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(
                          Icons.arrow_forward_ios,
                          color: Colors.white,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  // -----------------------------------------------------------------
  // My RAEs Section
  // -----------------------------------------------------------------

  Widget _buildMyRaesSection() {
    return StreamBuilder<List<OnboardedRae>>(
      stream: _smeService.myRaesStream(_smeUid),
      builder: (context, snapshot) {
        final raes = snapshot.data ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.people_outline, size: 18, color: _purpleDeep),
                const SizedBox(width: 8),
                const TextLocalized(
                  'My RAEs',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (raes.isNotEmpty)
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SmeMyRaesScreen(),
                      ),
                    ),
                    child: const TextLocalized(
                      'View All',
                      style: TextStyle(fontSize: 13, color: _purpleDeep),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (raes.isEmpty)
              _buildOnboardCta()
            else
              Column(
                children: [
                  // Show up to 3 RAEs
                  ...raes.take(3).map(_buildMyRaeTile),
                  const SizedBox(height: 10),
                  // Onboard new button
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final navigator = Navigator.of(context);
                        final profile = await _smeService.getSmeProfile(
                          _smeUid,
                        );
                        if (!mounted) return;
                        navigator.push(
                          MaterialPageRoute(
                            builder: (_) => OnboardRaeScreen(
                              smeUid: _smeUid,
                              smeDistrict: profile['district'] ?? '',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.person_add, size: 18),
                      label: const TextLocalized('Onboard New RAE'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _purpleDeep,
                        side: const BorderSide(color: _purpleDeep),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _buildOnboardCta() {
    return Container(
      padding: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(Icons.people_outline, size: 40, color: Colors.grey[300]),
          const SizedBox(height: 10),
          TextLocalized(
            'No RAEs onboarded yet',
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () async {
              final profile = await _smeService.getSmeProfile(_smeUid);
              if (!mounted) return;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OnboardRaeScreen(
                    smeUid: _smeUid,
                    smeDistrict: profile['district'] ?? '',
                  ),
                ),
              );
            },
            icon: const Icon(Icons.person_add, size: 18),
            label: const TextLocalized('Onboard Your First RAE'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _purpleDeep,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyRaeTile(OnboardedRae rae) {
    final isPreRegistered = rae.uid.startsWith('pre_rae_');

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: _purpleDeep.withValues(alpha: 0.1),
            child: TextLocalized(
              rae.name.isNotEmpty ? rae.name[0].toUpperCase() : 'R',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                color: _purpleDeep,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized(
                  rae.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.phone_outlined,
                      size: 12,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(width: 4),
                    TextLocalized(
                      rae.phone,
                      style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                    ),
                    const SizedBox(width: 10),
                    Icon(
                      Icons.location_on_outlined,
                      size: 12,
                      color: Colors.grey[400],
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: TextLocalized(
                        rae.district,
                        style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: isPreRegistered
                  ? Colors.orange.shade50
                  : Colors.green.shade50,
              borderRadius: BorderRadius.circular(6),
            ),
            child: TextLocalized(
              isPreRegistered ? 'Pending' : 'Active',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: isPreRegistered
                    ? Colors.orange.shade700
                    : Colors.green.shade700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------
  // Active Conversations
  // -----------------------------------------------------------------

  Widget _buildConversationsSection() {
    return StreamBuilder<List<ConversationItem>>(
      stream: _smeService.conversationsStream(_smeUid),
      builder: (context, snapshot) {
        final conversations = snapshot.data ?? [];
        final newCount = _smeService.countUnread(conversations);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Section header
            Row(
              children: [
                const Icon(Icons.chat_bubble_outline, size: 18),
                const SizedBox(width: 8),
                const TextLocalized(
                  'Active Conversations',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                if (newCount > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextLocalized(
                      '$newCount New',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (conversations.isEmpty)
              _buildEmptyCard(
                'No active conversations',
                Icons.chat_bubble_outline,
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: conversations
                        .map((c) => _buildConversationTile(c))
                        .toList(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildConversationTile(ConversationItem convo) {
    final hasUnread = convo.unreadCount > 0;
    final timeStr = _formatTime(convo.lastMessageAt);

    return InkWell(
      onTap: () {
        // Navigate to chat screen
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              conversationId: convo.id,
              raeName: convo.raeName,
              raeCode: convo.raeCode,
              raeUid: convo.raeUid,
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: hasUnread
              ? const Color(0xFFF0FFF4) // light green tint for unread
              : Colors.white,
          border: Border(
            left: BorderSide(
              color: hasUnread ? const Color(0xFF27AE60) : Colors.transparent,
              width: 4,
            ),
            bottom: BorderSide(color: Colors.grey[100]!, width: 1),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Text block
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextLocalized(
                    convo.raeName,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: hasUnread ? FontWeight.bold : FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  TextLocalized(
                    convo.raeCode,
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                  const SizedBox(height: 4),
                  TextLocalized(
                    convo.lastMessage,
                    style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Time + unread badge column
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextLocalized(
                  timeStr,
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
                const SizedBox(height: 6),
                if (hasUnread)
                  Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Color(0xFF27AE60),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: TextLocalized(
                        '${convo.unreadCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // -----------------------------------------------------------------
  // Pending Advisory Requests
  // -----------------------------------------------------------------

  Widget _buildPendingRequestsSection() {
    return FutureBuilder<String?>(
      future: _smeService.getSmeProfile(_smeUid).then((p) => p['district']),
      builder: (context, districtSnapshot) {
        final smeDistrict = districtSnapshot.data ?? '';

        if (smeDistrict.isEmpty) {
          return const SizedBox.shrink();
        }

        return StreamBuilder<List<ConversationItem>>(
          stream: _smeService.pendingRequestsStream(smeDistrict),
          builder: (context, snapshot) {
            final pendingRequests = snapshot.data ?? [];

            if (pendingRequests.isEmpty) {
              return const SizedBox.shrink(); // Hide section when no pending requests
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Section header
                Row(
                  children: [
                    const Icon(
                      Icons.pending_actions,
                      size: 18,
                      color: Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    const TextLocalized(
                      'Pending Advisory Requests',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade600,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: TextLocalized(
                        '${pendingRequests.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Column(
                      children: pendingRequests
                          .map((req) => _buildPendingRequestTile(req))
                          .toList(),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPendingRequestTile(ConversationItem request) {
    final timeStr = _formatTime(request.lastMessageAt);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        border: Border(
          left: BorderSide(color: Colors.orange.shade600, width: 4),
          bottom: BorderSide(color: Colors.grey[100]!, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Request content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TextLocalized(
                      request.raeName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: TextLocalized(
                        request.raeDistrict,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                TextLocalized(
                  request.raeCode,
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
                const SizedBox(height: 6),
                TextLocalized(
                  request.lastMessage,
                  style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                TextLocalized(
                  timeStr,
                  style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Accept button
          ElevatedButton(
            onPressed: () => _acceptRequest(request),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF27AE60),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const TextLocalized(
              'Accept',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Accept a pending advisory request
  Future<void> _acceptRequest(ConversationItem request) async {
    try {
      // Update conversation: assign SME and change status to active
      await _smeService.acceptAdvisoryRequest(
        conversationId: request.id,
        smeUid: _smeUid,
      );

      // Best effort: notify the RAE that SME has accepted.
      try {
        final smeProfile = await _smeService.getSmeProfile(_smeUid);
        final smeName = smeProfile['name'] ?? 'District Advisor';
        await FCMSenderService.sendAdvisoryAcceptedNotification(
          raeUid: request.raeUid,
          smeName: smeName,
          conversationId: request.id,
        );
      } catch (notifyErr) {
        debugPrint('⚠️ Advisory accepted notification failed: $notifyErr');
      }

      if (!mounted) return;

      // Show success and navigate to chat
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextLocalized('✅ Request accepted! Chat started.'),
          backgroundColor: Color(0xFF27AE60),
          duration: Duration(seconds: 2),
        ),
      );

      // Navigate to chat screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: request.id,
            raeName: request.raeName,
            raeCode: request.raeCode,
            raeUid: request.raeUid,
          ),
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
    }
  }

  // -----------------------------------------------------------------
  // Recent Issues & Complaints
  // -----------------------------------------------------------------

  Widget _buildIssuesSection() {
    return StreamBuilder<List<IssueItem>>(
      stream: _smeService.issuesStream(_smeUid),
      builder: (context, snapshot) {
        final issues = snapshot.data ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.description_outlined, size: 18),
                SizedBox(width: 8),
                TextLocalized(
                  'Recent Issues & Complaints',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (issues.isEmpty)
              _buildEmptyCard('No issues reported', Icons.check_circle_outline)
            else
              Column(children: issues.map(_buildIssueCard).toList()),
          ],
        );
      },
    );
  }

  Widget _buildIssueCard(IssueItem issue) {
    final isOpen = issue.status == 'open';
    final statusColor = isOpen
        ? const Color(0xFFE74C3C)
        : const Color(0xFF27AE60);

    Color priorityColor;
    switch (issue.priority) {
      case 'high':
        priorityColor = const Color(0xFFE74C3C);
        break;
      case 'low':
        priorityColor = const Color(0xFF27AE60);
        break;
      default:
        priorityColor = Colors.grey[700]!;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header row: name + status badge + priority pill
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextLocalized(
                      issue.raeName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextLocalized(
                      issue.title,
                      style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // Status badge (Open / Resolved)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextLocalized(
                      isOpen ? 'Open' : 'Resolved',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  // Priority pill (outlined)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: TextLocalized(
                      _capitalize(issue.priority),
                      style: TextStyle(
                        fontSize: 11,
                        color: priorityColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // View Details button (full-width outlined)
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                // Show a dialog with description
                showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: TextLocalized(issue.title),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextLocalized('RAE: ${issue.raeName}'),
                        const SizedBox(height: 8),
                        TextLocalized(
                          issue.description.isNotEmpty
                              ? issue.description
                              : 'No description provided.',
                        ),
                      ],
                    ),
                    actions: [
                      if (isOpen)
                        TextButton(
                          onPressed: () async {
                            Navigator.pop(ctx);
                            try {
                              await _smeService.resolveIssue(issue.id);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: TextLocalized(
                                      'Issue marked as resolved',
                                    ),
                                    backgroundColor: Color(0xFF27AE60),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: TextLocalized('Error: $e')),
                                );
                              }
                            }
                          },
                          child: const TextLocalized('Mark Resolved'),
                        ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const TextLocalized('Close'),
                      ),
                    ],
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: Colors.grey[300]!),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              child: const TextLocalized(
                'View Details',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------
  // District Performance Overview
  // -----------------------------------------------------------------

  Widget _buildDistrictPerformanceSection() {
    return FutureBuilder<SmeDistrictPerformance>(
      future: _smeService.getDistrictPerformance(_smeUid),
      builder: (context, snapshot) {
        final perf = snapshot.data ?? const SmeDistrictPerformance();
        final loading = snapshot.connectionState == ConnectionState.waiting;

        final rows = [
          _PerfRow(
            label: 'Total Orders (This Month)',
            value: loading ? '…' : '${perf.totalOrdersThisMonth}',
          ),
          _PerfRow(
            label: 'Active RAEs',
            value: loading ? '…' : '${perf.activeRaes} / ${perf.totalRaes}',
          ),
          _PerfRow(
            label: 'Villages Covered',
            value: loading ? '…' : '${perf.villagesCovered}',
          ),
          _PerfRow(
            label: 'Farmers Served',
            value: loading ? '…' : '${perf.farmersServed}',
          ),
        ];

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.trending_up, size: 18),
                  SizedBox(width: 8),
                  TextLocalized(
                    'District Performance Overview',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...rows.map(_buildPerfRow),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPerfRow(_PerfRow row) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: TextLocalized(
              row.label,
              style: TextStyle(fontSize: 14, color: Colors.grey[700]),
            ),
          ),
          TextLocalized(
            row.value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------
  // Activity Log
  // -----------------------------------------------------------------

  Widget _buildActivityLogSection() {
    return FutureBuilder<SmeActivityLog>(
      future: _smeService.getActivityLog(_smeUid),
      builder: (context, snapshot) {
        final log = snapshot.data ?? const SmeActivityLog();
        final loading = snapshot.connectionState == ConnectionState.waiting;

        final rows = [
          _PerfRow(
            label: 'Chats Resolved',
            value: loading ? '…' : '${log.chatsResolved}',
          ),
          _PerfRow(
            label: 'Issues Handled',
            value: loading ? '…' : '${log.issuesHandled}',
          ),
          _PerfRow(
            label: 'RAEs Mentored',
            value: loading ? '…' : '${log.raesMentored}',
          ),
        ];

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const TextLocalized(
                'My Activity Log',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.bar_chart, size: 14, color: Colors.blue),
                  const SizedBox(width: 6),
                  TextLocalized(
                    'Activity logs help calculate your honorarium',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              ...rows.map(_buildPerfRow),
            ],
          ),
        );
      },
    );
  }

  // -----------------------------------------------------------------
  // My Advisories Section
  // -----------------------------------------------------------------

  Widget _buildAdvisoriesSection() {
    return StreamBuilder<List<Advisory>>(
      stream: _advisoryService.advisoriesBySmeStream(_smeUid),
      builder: (context, snapshot) {
        final advisories = snapshot.data ?? [];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.campaign_outlined,
                  size: 18,
                  color: Color(0xFF7B2FDC),
                ),
                const SizedBox(width: 8),
                const TextLocalized(
                  'My Advisories',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmeAdvisoriesScreen(),
                    ),
                  ),
                  child: TextLocalized(
                    advisories.isEmpty ? 'Post One' : 'View All',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7B2FDC),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (advisories.isEmpty)
              _buildEmptyCard(
                'No advisories posted yet',
                Icons.campaign_outlined,
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Column(
                    children: advisories.take(3).map((a) {
                      final diff = DateTime.now().difference(a.createdAt);
                      String timeStr;
                      if (diff.inMinutes < 60) {
                        timeStr = '${diff.inMinutes}m ago';
                      } else if (diff.inHours < 24) {
                        timeStr = '${diff.inHours}h ago';
                      } else {
                        timeStr = '${diff.inDays}d ago';
                      }
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          border: Border(
                            left: const BorderSide(
                              color: Color(0xFF7B2FDC),
                              width: 4,
                            ),
                            bottom: BorderSide(
                              color: Colors.grey[100]!,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextLocalized(
                                    a.title,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  TextLocalized(
                                    a.content,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextLocalized(
                              timeStr,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey[400],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // -----------------------------------------------------------------
  // Empty State Card
  // -----------------------------------------------------------------

  Widget _buildEmptyCard(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(32),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: Colors.grey[300]),
          const SizedBox(height: 10),
          TextLocalized(
            message,
            style: TextStyle(fontSize: 14, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  // -----------------------------------------------------------------
  // FAB (sign-out drawer)
  // -----------------------------------------------------------------

  Widget _buildFab(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: _greenFab,
      onPressed: () {
        _showBottomMenu(context);
      },
      child: const Icon(Icons.menu, color: Colors.white),
    );
  }

  void _showBottomMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.dashboard),
                title: const TextLocalized('Dashboard'),
                onTap: () => Navigator.pop(ctx),
              ),
              ListTile(
                leading: const Icon(Icons.people_outline),
                title: const TextLocalized('My RAEs'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const SmeMyRaesScreen()),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.pending_actions),
                title: const TextLocalized('Order Approvals'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmeOrderApprovalScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.chat_bubble_outline),
                title: const TextLocalized('All Conversations'),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: TextLocalized('All Conversations – Coming Soon'),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: const TextLocalized('All Issues'),
                onTap: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: TextLocalized('All Issues – Coming Soon'),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.campaign_outlined),
                title: const TextLocalized('Advisories'),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SmeAdvisoriesScreen(),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const TextLocalized('My Profile'),
                onTap: () {
                  Navigator.pop(ctx);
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
                  Navigator.pop(ctx);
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
                  Navigator.pop(ctx);
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const TextLocalized('Sign Out'),
                      content: const TextLocalized(
                        'Are you sure you want to sign out?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, false),
                          child: const TextLocalized('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dCtx, true),
                          child: const TextLocalized('Sign Out'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && context.mounted) {
                    await AuthService().signOut();
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // -----------------------------------------------------------------
  // Helpers
  // -----------------------------------------------------------------

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) {
      // Show HH:MM for today
      final h = dt.hour.toString().padLeft(2, '0');
      final m = dt.minute.toString().padLeft(2, '0');
      return '$h:$m';
    }
    return 'Yesterday';
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

// -----------------------------------------------------------------
// Small data holders (private to this file)
// -----------------------------------------------------------------

class _StatCardData {
  final int count;
  final String label;
  final IconData icon;
  final Color color;
  const _StatCardData({
    required this.count,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class _PerfRow {
  final String label;
  final String value;
  const _PerfRow({required this.label, required this.value});
}
