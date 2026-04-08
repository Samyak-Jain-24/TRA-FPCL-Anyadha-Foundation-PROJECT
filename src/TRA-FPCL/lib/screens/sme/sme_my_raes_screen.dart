import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import '../../services/sme_service.dart';
import 'onboard_rae_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// "My RAEs" screen — lists all RAEs onboarded by the current SME.
///
/// Features:
///   – Realtime stream of onboarded RAEs
///   – Search by name, phone, or district
///   – FAB to onboard a new RAE
///   – Tap to view details, long-press or swipe to delete (pre-registered only)
class SmeMyRaesScreen extends StatefulWidget {
  const SmeMyRaesScreen({super.key});

  @override
  State<SmeMyRaesScreen> createState() => _SmeMyRaesScreenState();
}

class _SmeMyRaesScreenState extends State<SmeMyRaesScreen> {
  final _smeService = SmeService();
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';

  static const _purple = Color(0xFF7B2FDC);
  static const _purpleMid = Color(0xFF5B1FA8);

  String get _smeUid =>
      firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<OnboardedRae> _applyFilter(List<OnboardedRae> raes) {
    if (_searchQuery.isEmpty) return raes;
    return raes.where((r) {
      return r.name.toLowerCase().contains(_searchQuery) ||
          r.phone.toLowerCase().contains(_searchQuery) ||
          r.village.toLowerCase().contains(_searchQuery) ||
          r.mandal.toLowerCase().contains(_searchQuery) ||
          r.district.toLowerCase().contains(_searchQuery);
    }).toList();
  }

  Future<void> _navigateToOnboard() async {
    final profile = await _smeService.getSmeProfile(_smeUid);
    if (!mounted) return;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OnboardRaeScreen(
          smeUid: _smeUid,
          smeDistrict: profile['district'] ?? '',
        ),
      ),
    );

    if (result == true && mounted) {
      // Stream auto-refreshes, but show a snackbar confirmation
    }
  }

  Future<void> _deleteRae(OnboardedRae rae) async {
    if (!rae.uid.startsWith('pre_rae_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextLocalized(
            'Cannot delete an RAE who has already signed in.',
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const TextLocalized('Delete RAE'),
        content: TextLocalized(
          'Are you sure you want to remove ${rae.name} from your onboarded RAEs?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const TextLocalized('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const TextLocalized(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _smeService.deleteOnboardedRae(rae.uid);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: TextLocalized('RAE removed successfully'),
              backgroundColor: Color(0xFF27AE60),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: TextLocalized('Error: ${e.toString()}'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  void _showRaeDetails(OnboardedRae rae) {
    final isPreRegistered = rae.uid.startsWith('pre_rae_');
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: _purple.withValues(alpha: 0.1),
                  child: TextLocalized(
                    rae.name.isNotEmpty ? rae.name[0].toUpperCase() : 'R',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _purple,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(
                        rae.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isPreRegistered
                              ? Colors.orange.shade100
                              : Colors.green.shade100,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: TextLocalized(
                          isPreRegistered ? 'Pre-registered' : 'Active',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isPreRegistered
                                ? Colors.orange.shade800
                                : Colors.green.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 12),

            _detailRow(Icons.phone_outlined, 'Phone', rae.phone),
            const SizedBox(height: 10),
            _detailRow(
              Icons.home_work_outlined,
              'Village',
              rae.village.isNotEmpty ? rae.village : '-',
            ),
            const SizedBox(height: 10),
            _detailRow(
              Icons.map_outlined,
              'Mandal',
              rae.mandal.isNotEmpty ? rae.mandal : '-',
            ),
            const SizedBox(height: 10),
            _detailRow(Icons.location_on_outlined, 'District', rae.district),
            if (rae.email != null && rae.email!.isNotEmpty) ...[
              const SizedBox(height: 10),
              _detailRow(Icons.email_outlined, 'Email', rae.email!),
            ],
            const SizedBox(height: 10),
            _detailRow(
              Icons.calendar_today_outlined,
              'Onboarded',
              _formatDate(rae.createdAt),
            ),
            const SizedBox(height: 20),

            if (isPreRegistered)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _deleteRae(rae);
                  },
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  label: const TextLocalized(
                    'Remove RAE',
                    style: TextStyle(color: Colors.red),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.grey[500]),
        const SizedBox(width: 10),
        TextLocalized(
          '$label: ',
          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
        ),
        Expanded(
          child: TextLocalized(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime dt) {
    final months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            // Search bar
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText:
                      'Search by name, phone, village, mandal, or district…',
                  prefixIcon: Icon(
                    Icons.search,
                    color: Colors.grey[400],
                    size: 20,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: _purple, width: 2),
                  ),
                ),
              ),
            ),
            // RAE list
            Expanded(
              child: StreamBuilder<List<OnboardedRae>>(
                stream: _smeService.myRaesStream(_smeUid),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final allRaes = snapshot.data ?? [];
                  final raes = _applyFilter(allRaes);

                  if (allRaes.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 64,
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 16),
                          TextLocalized(
                            'No RAEs onboarded yet',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey[500],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextLocalized(
                            'Tap + to onboard your first RAE',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[400],
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (raes.isEmpty) {
                    return Center(
                      child: TextLocalized(
                        'No RAEs match your search',
                        style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                      ),
                    );
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    itemCount: raes.length + 1, // +1 for summary card
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _buildSummaryCard(allRaes);
                      }
                      return _buildRaeCard(raes[index - 1]);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: _purple,
        onPressed: _navigateToOnboard,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 8, 20, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_purple, _purpleMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized(
                  'My RAEs',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 2),
                TextLocalized(
                  'RAEs onboarded by you',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(List<OnboardedRae> allRaes) {
    final preRegistered = allRaes
        .where((r) => r.uid.startsWith('pre_rae_'))
        .length;
    final active = allRaes.length - preRegistered;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_purple, _purpleMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _summaryItem('${allRaes.length}', 'Total RAEs'),
          Container(width: 1, height: 40, color: Colors.white30),
          _summaryItem('$active', 'Active'),
          Container(width: 1, height: 40, color: Colors.white30),
          _summaryItem('$preRegistered', 'Pre-registered'),
        ],
      ),
    );
  }

  Widget _summaryItem(String count, String label) {
    return Column(
      children: [
        TextLocalized(
          count,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        TextLocalized(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildRaeCard(OnboardedRae rae) {
    final isPreRegistered = rae.uid.startsWith('pre_rae_');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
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
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showRaeDetails(rae),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Avatar
              CircleAvatar(
                radius: 22,
                backgroundColor: _purple.withValues(alpha: 0.1),
                child: TextLocalized(
                  rae.name.isNotEmpty ? rae.name[0].toUpperCase() : 'R',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: _purple,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextLocalized(
                            rae.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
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
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.phone_outlined,
                          size: 13,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(width: 4),
                        TextLocalized(
                          rae.phone,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                        const SizedBox(width: 14),
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextLocalized(
                            [
                              rae.village,
                              rae.mandal,
                              rae.district,
                            ].where((p) => p.trim().isNotEmpty).join(', '),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[500],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey[300]),
            ],
          ),
        ),
      ),
    );
  }
}
