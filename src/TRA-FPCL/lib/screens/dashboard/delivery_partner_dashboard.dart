import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/delivery_service.dart';
import '../../services/location_service.dart';
import '../../services/auth_service.dart';
import '../profile/profile_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';
import 'package:tra_fpcl_app/widgets/language_picker_sheet.dart';

/// Delivery Partner Dashboard
///
/// Amber/orange gradient header, themed with warm tones.
/// Sections:
///   - Stat cards (Pending Deliveries, Confirmed Today)
///   - Pending Deliveries list with OTP confirmation dialog
///   - Completed Deliveries history
class DeliveryPartnerDashboard extends StatefulWidget {
  final DeliveryService? deliveryService;
  final LocationService? locationService;
  final String? partnerUid;
  final Map<String, dynamic>? initialProfileData;

  const DeliveryPartnerDashboard({
    super.key,
    this.deliveryService,
    this.locationService,
    this.partnerUid,
    this.initialProfileData,
  });

  @override
  State<DeliveryPartnerDashboard> createState() =>
      _DeliveryPartnerDashboardState();
}

class _DeliveryPartnerDashboardState extends State<DeliveryPartnerDashboard>
    with SingleTickerProviderStateMixin {
  // -- Colours ----------------------------------------------------------------
  static const _amber = Color(0xFFE65100);
  static const _amberLight = Color(0xFFF57C00);
  static const _greenConfirmed = Color(0xFF16A34A);

  late final DeliveryService _service;
  late final LocationService _locationService;
  late final String _partnerUid;

  String _partnerName = 'Delivery Partner';
  bool _isLoading = true;
  List<Map<String, dynamic>> _pending = [];
  List<Map<String, dynamic>> _completed = [];
  final Map<String, String> _activeTripSessionsByOrder = {};
  final Set<String> _startingTrips = {};
  DeliveryStats _stats = const DeliveryStats(pendingDeliveries: 0, confirmedToday: 0);

  @override
  void initState() {
    super.initState();
    _service = widget.deliveryService ?? DeliveryService();
    _locationService = widget.locationService ?? LocationService();

    if (widget.initialProfileData != null) {
      _partnerName = widget.initialProfileData!['name'] ?? 'Delivery Partner';
    }

    String fallbackUid = '';
    if (widget.partnerUid == null) {
      try {
        fallbackUid = firebase_auth.FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    _partnerUid = widget.partnerUid ?? fallbackUid;

    if (widget.initialProfileData == null && _partnerUid.isNotEmpty) {
      _loadProfile();
    }
    _loadData();
  }

  Future<void> _loadProfile() async {
    try {
      final _supabase = Supabase.instance.client;
      final row = await _supabase
          .from('profiles')
          .select('name')
          .eq('uid', _partnerUid)
          .maybeSingle();
      if (row != null && mounted) {
        setState(() => _partnerName = row['name']?.toString() ?? 'Delivery Partner');
      }
    } catch (_) {}
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _service.getPendingDeliveries(),
        _service.getRecentDeliveries(limit: 10),
        _service.getStats(),
      ]);
      if (mounted) {
        final pending = results[0] as List<Map<String, dynamic>>;
        final completed = results[1] as List<Map<String, dynamic>>;
        final stats = results[2] as DeliveryStats;

        final activeSessions = <String, String>{};
        for (final order in pending) {
          final orderId = order['id']?.toString() ?? '';
          final trackingStatus = order['tracking_status']?.toString() ?? '';
          final sessionId = order['tracking_session_id']?.toString() ?? '';
          if (orderId.isNotEmpty &&
              sessionId.isNotEmpty &&
              trackingStatus == 'in_transit') {
            activeSessions[orderId] = sessionId;
          }
        }

        setState(() {
          _pending = pending;
          _completed = completed;
          _stats = stats;
          _activeTripSessionsByOrder
            ..clear()
            ..addAll(activeSessions);
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _locationService.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: SafeArea(
        child: RefreshIndicator(
          color: _amber,
          onRefresh: _loadData,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: _buildHeader()),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      _buildStatCards(),
                      const SizedBox(height: 20),
                      _buildPendingSection(),
                      const SizedBox(height: 20),
                      _buildCompletedSection(),
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  // -------------------------------------------------------------------------
  // Header
  // -------------------------------------------------------------------------

  Widget _buildHeader() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_amber, _amberLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.local_shipping_outlined,
                    color: Colors.white, size: 26),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TextLocalized(
                      'Delivery Partner',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                    ),
                    TextLocalized(
                      _partnerName,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.person_outline,
                    color: Colors.white, size: 26),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white, size: 24),
                onPressed: _loadData,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Info pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.info_outline, color: Colors.white70, size: 16),
                SizedBox(width: 6),
                TextLocalized(
                  'Enter OTP from RAE to confirm deliveries',
                  style:
                      TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Stat Cards
  // -------------------------------------------------------------------------

  Widget _buildStatCards() {
    return Row(
      children: [
        Expanded(
          child: _statCard(
            icon: Icons.pending_actions,
            iconBg: _amber,
            value: _isLoading ? '–' : '${_stats.pendingDeliveries}',
            label: 'Pending\nDeliveries',
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _statCard(
            icon: Icons.check_circle_outline,
            iconBg: _greenConfirmed,
            value: _isLoading ? '–' : '${_stats.confirmedToday}',
            label: 'Confirmed\nToday',
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color iconBg,
    required String value,
    required String label,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: iconBg.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconBg, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized(value,
                    style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF111827))),
                TextLocalized(label,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Pending Deliveries
  // -------------------------------------------------------------------------

  Widget _buildPendingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.local_shipping_outlined,
                size: 20, color: Color(0xFFE65100)),
            const SizedBox(width: 8),
            const TextLocalized(
              'Pending Deliveries',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827)),
            ),
            const Spacer(),
            if (_pending.isNotEmpty)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: _amber,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: TextLocalized(
                  '${_pending.length}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          const Center(
              child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator()))
        else if (_pending.isEmpty)
          _emptyCard(
            icon: Icons.check_circle_outline,
            iconColor: _greenConfirmed,
            message: 'No pending deliveries',
            subtitle: 'All orders have been delivered!',
          )
        else
          Column(
            children: _pending
                .map((order) => _pendingOrderCard(order))
                .toList(),
          ),
      ],
    );
  }

  Widget _pendingOrderCard(Map<String, dynamic> order) {
    final orderId = order['id']?.toString() ?? '';
    final displayId = 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}';
    final raeName = order['rae_name']?.toString() ?? 'RAE';
    final district = order['rae_district']?.toString() ?? '';
    final orderStatus = order['status']?.toString() ?? '';
    final trackingStatus = order['tracking_status']?.toString() ?? '';
    final hasStartedTrip = _activeTripSessionsByOrder.containsKey(orderId) ||
        trackingStatus == 'in_transit';
    final isStartingTrip = _startingTrips.contains(orderId);
    final amount = (order['total_amount'] as num?)?.toDouble() ?? 0;
    final dispatchedAt = DateTime.tryParse(
        order['dispatched_at']?.toString() ?? '');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFED7AA)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: order ID + status badge
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _amber.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.inventory_2_outlined,
                      color: _amber, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextLocalized(displayId,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF111827))),
                      TextLocalized(
                        raeName +
                            (district.isNotEmpty ? ' • $district' : ''),
                        style: const TextStyle(
                            fontSize: 13, color: Color(0xFF6B7280)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const TextLocalized(
                    'In Transit',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFD97706)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Info row
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _infoItem('Order Value',
                          '₹${_fmtAmount(amount)}',
                          valueColor: _greenConfirmed),
                      if (dispatchedAt != null)
                        _infoItem('Dispatched',
                            _fmtDate(dispatchedAt)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Start/confirm button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isStartingTrip
                    ? null
                    : () {
                        if (orderStatus == 'dispatched' && !hasStartedTrip) {
                          _handleStartTrip(order);
                        } else {
                          _showOtpConfirmDialog(context, order);
                        }
                      },
                icon: isStartingTrip
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Icon(
                        (orderStatus == 'dispatched' && !hasStartedTrip)
                            ? Icons.play_arrow_rounded
                            : Icons.lock_open_outlined,
                        size: 18,
                      ),
                label: TextLocalized(
                  (orderStatus == 'dispatched' && !hasStartedTrip)
                      ? 'Start Trip'
                      : 'Enter OTP to Deliver',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _amber,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleStartTrip(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString() ?? '';
    final partnerId = _partnerUid;

    if (orderId.isEmpty || partnerId.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: TextLocalized('Unable to start trip. Missing order/partner context.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    if (_startingTrips.contains(orderId)) return;

    setState(() => _startingTrips.add(orderId));

    try {
      var sessionId = order['tracking_session_id']?.toString() ?? '';
      if (sessionId.isEmpty) {
        sessionId = await _locationService.ensureSessionForOrder(
          orderId: orderId,
          deliveryPartnerId: partnerId,
        );
      }

      final started = await _locationService.startTrip(sessionId);
      if (!started) {
        throw Exception('Location permission denied or location services are off.');
      }

      if (!mounted) return;
      setState(() {
        _activeTripSessionsByOrder[orderId] = sessionId;
        order['tracking_session_id'] = sessionId;
        order['tracking_status'] = 'in_transit';
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextLocalized('Trip started. Live tracking is now active.'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('Failed to start trip: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _startingTrips.remove(orderId));
      }
    }
  }

  // -------------------------------------------------------------------------
  // Completed Deliveries
  // -------------------------------------------------------------------------

  Widget _buildCompletedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.check_circle_outline,
                size: 20, color: Color(0xFF16A34A)),
            SizedBox(width: 8),
            TextLocalized(
              'Completed Deliveries',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_completed.isEmpty)
          _emptyCard(
            icon: Icons.history,
            iconColor: Colors.grey,
            message: 'No completed deliveries yet',
            subtitle: 'Confirmed deliveries will appear here.',
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2))
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Column(
                children: _completed
                    .asMap()
                    .entries
                    .map((entry) =>
                        _completedTile(entry.value, entry.key == _completed.length - 1))
                    .toList(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _completedTile(Map<String, dynamic> order, bool isLast) {
    final orderId = order['id']?.toString() ?? '';
    final displayId = 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}';
    final raeName = order['rae_name']?.toString() ?? 'RAE';
    final amount = (order['total_amount'] as num?)?.toDouble() ?? 0;
    final updatedAt = DateTime.tryParse(order['updated_at']?.toString() ?? '');

    return Container(
      decoration: BoxDecoration(
        border: isLast
            ? null
            : const Border(
                bottom: BorderSide(color: Color(0xFFF3F4F6))),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _greenConfirmed.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check,
                color: _greenConfirmed, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextLocalized(displayId,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF111827))),
                TextLocalized(raeName,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF6B7280))),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              TextLocalized('₹${_fmtAmount(amount)}',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: _greenConfirmed)),
              if (updatedAt != null)
                TextLocalized(_fmtDate(updatedAt),
                    style: const TextStyle(
                        fontSize: 11, color: Color(0xFF9CA3AF))),
            ],
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // OTP Confirmation Dialog
  // -------------------------------------------------------------------------

  void _showOtpConfirmDialog(
      BuildContext context, Map<String, dynamic> order) {
    final orderId = order['id']?.toString() ?? '';
    final displayId = 'ORD${orderId.substring(0, 6).toUpperCase().replaceAll('-', '')}';
    final raeName = order['rae_name']?.toString() ?? 'RAE';
    final district = order['rae_district']?.toString() ?? '';
    final amount = (order['total_amount'] as num?)?.toDouble() ?? 0;

    final controllers =
        List.generate(6, (_) => TextEditingController());
    final focusNodes = List.generate(6, (_) => FocusNode());

    String? errorText;
    bool isConfirming = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            void handleConfirm() async {
              final otp = controllers.map((c) => c.text).join();
              if (otp.length != 6) {
                setModal(() =>
                    errorText = 'Please enter the complete 6-digit OTP.');
                return;
              }
              setModal(() {
                isConfirming = true;
                errorText = null;
              });

              final result = await _service.confirmDelivery(
                orderId: orderId,
                enteredOtp: otp,
              );

              if (!ctx.mounted) return;

              if (result.success) {
                final tripSessionId = _activeTripSessionsByOrder[orderId] ??
                    order['tracking_session_id']?.toString();
                if (tripSessionId != null && tripSessionId.isNotEmpty) {
                  await _locationService.stopTrip(tripSessionId);
                  if (mounted) {
                    setState(() {
                      _activeTripSessionsByOrder.remove(orderId);
                    });
                  }
                }

                if (!ctx.mounted || !mounted) return;

                Navigator.pop(ctx);
                _showSuccessDialog(displayId);
                await _loadData();
              } else {
                setModal(() {
                  isConfirming = false;
                  errorText = result.error;
                  // Clear the OTP boxes on failure
                  for (final c in controllers) {
                    c.clear();
                  }
                  if (focusNodes.isNotEmpty) {
                    FocusScope.of(ctx).requestFocus(focusNodes[0]);
                  }
                });
              }
            }

            return Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  24,
                  MediaQuery.of(ctx).viewInsets.bottom + 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Handle bar
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Title
                  const Row(
                    children: [
                      Icon(Icons.lock_open_outlined,
                          color: Color(0xFFE65100), size: 26),
                      SizedBox(width: 10),
                      TextLocalized(
                        'Confirm Delivery',
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF111827)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Order card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFBD38D)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextLocalized(displayId,
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF111827))),
                        const SizedBox(height: 4),
                        TextLocalized(
                          '$raeName${district.isNotEmpty ? ' • $district' : ''}',
                          style: const TextStyle(
                              fontSize: 13, color: Color(0xFF6B7280)),
                        ),
                        const SizedBox(height: 8),
                        TextLocalized(
                          'Order Value: ₹${_fmtAmount(amount)}',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF16A34A)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Instruction
                  const TextLocalized(
                    'Ask the RAE for the 6-digit OTP displayed on their dashboard',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 14, color: Color(0xFF6B7280)),
                  ),
                  const SizedBox(height: 16),

                  // 6-box OTP input
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(6, (index) {
                      return SizedBox(
                        width: 46,
                        height: 56,
                        child: TextField(
                          controller: controllers[index],
                          focusNode: focusNodes[index],
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          maxLength: 1,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF111827)),
                          decoration: InputDecoration(
                            counterText: '',
                            filled: true,
                            fillColor: errorText != null
                                ? Colors.red.shade50
                                : const Color(0xFFF9FAFB),
                            contentPadding: EdgeInsets.zero,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: errorText != null
                                      ? Colors.red
                                      : const Color(0xFFD1D5DB)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                  color: errorText != null
                                      ? Colors.red
                                      : const Color(0xFFD1D5DB)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(
                                  color: Color(0xFFE65100), width: 2),
                            ),
                          ),
                          onChanged: (val) {
                            if (val.isNotEmpty && index < 5) {
                              FocusScope.of(ctx)
                                  .requestFocus(focusNodes[index + 1]);
                            } else if (val.isEmpty && index > 0) {
                              FocusScope.of(ctx)
                                  .requestFocus(focusNodes[index - 1]);
                            }
                            // Clear error when typing
                            if (errorText != null) {
                              setModal(() => errorText = null);
                            }
                          },
                        ),
                      );
                    }),
                  ),

                  // Error message
                  if (errorText != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline,
                              color: Colors.red, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextLocalized(
                              errorText!,
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Confirm + Cancel buttons
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isConfirming
                              ? null
                              : () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            side: const BorderSide(
                                color: Color(0xFFD1D5DB)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const TextLocalized('Cancel',
                              style: TextStyle(
                                  color: Color(0xFF374151),
                                  fontWeight: FontWeight.w600)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed:
                              isConfirming ? null : handleConfirm,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _amber,
                            foregroundColor: Colors.white,
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: isConfirming
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white))
                              : const TextLocalized(
                                  'Confirm Delivery',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.bold),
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
      },
    );
  }

  void _showSuccessDialog(String displayId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _greenConfirmed.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle,
                  color: _greenConfirmed, size: 44),
            ),
            const SizedBox(height: 16),
            const TextLocalized(
              'Delivered!',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF111827)),
            ),
            const SizedBox(height: 8),
            TextLocalized(
              '$displayId has been successfully marked as delivered.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 14, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _greenConfirmed,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: const TextLocalized('Done',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // FAB
  // -------------------------------------------------------------------------

  Widget _buildFab(BuildContext context) {
    return FloatingActionButton(
      backgroundColor: _amber,
      foregroundColor: Colors.white,
      onPressed: () => _showFabMenu(context),
      child: const Icon(Icons.menu, size: 26),
    );
  }

  void _showFabMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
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
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const TextLocalized('My Profile'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const ProfileScreen()));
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
            ListTile(
              leading:
                  const Icon(Icons.logout, color: Colors.red),
              title: const TextLocalized('Sign Out',
                  style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const TextLocalized('Sign Out'),
                    content: const TextLocalized(
                        'Are you sure you want to sign out?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const TextLocalized('Cancel'),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const TextLocalized('Sign Out',
                            style: TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                );
                if (confirmed == true) await AuthService().signOut();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  Widget _emptyCard({
    required IconData icon,
    required Color iconColor,
    required String message,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        children: [
          Icon(icon, size: 48, color: iconColor.withValues(alpha: 0.4)),
          const SizedBox(height: 12),
          TextLocalized(message,
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151))),
          const SizedBox(height: 4),
          TextLocalized(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 13, color: Color(0xFF9CA3AF))),
        ],
      ),
    );
  }

  Widget _infoItem(String label, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextLocalized(label,
            style: const TextStyle(
                fontSize: 11, color: Color(0xFF9CA3AF))),
        TextLocalized(value,
            style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: valueColor ?? const Color(0xFF111827))),
      ],
    );
  }

  String _fmtAmount(double amount) {
    if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    } else if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}K';
    }
    return amount.toStringAsFixed(0);
  }

  String _fmtDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  }
}
