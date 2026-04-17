import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';
import '../../services/payment_service.dart';
import 'live_tracking_screen.dart';

/// Full order detail screen for RAE users.
/// Shows 4-step progress stepper, item list, supplier info, and admin notes.
class OrderDetailScreen extends StatefulWidget {
  /// Raw UUID from the orders table. Empty string for demo orders.
  final String orderId;

  /// Human-readable display id (e.g. '#A1B2C3D4' or 'ORD1234').
  final String displayId;

  /// When true, shows realistic demo data without Supabase calls.
  final bool isDemo;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.displayId,
    this.isDemo = false,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  static const _green = Color(0xFF2E9B33);

  final _supabase = Supabase.instance.client;

  bool _loading = true;
  String? _error;

  // Order fields
  String _status = 'pending';
  String _createdAt = '';
  double _subtotal = 0;
  double _gstAmount = 0;
  double _totalAmount = 0;

  // Notes-parsed fields
  String? _approvedBy;
  String? _approvedAt;
  String? _supplierName;
  String? _driverName;
  String? _vehicleNumber;
  String? _paymentReference;
  String? _paymentReceiptUrl;
  bool _uploadingReceipt = false;
  bool _hasActiveTracking = false;

  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    if (widget.isDemo) {
      _loadDemo();
    } else {
      _loadOrder();
    }
  }

  void _loadDemo() {
    setState(() {
      _status = 'dispatched';
      _createdAt = '2024-06-01';
      _subtotal = 4120.0;
      _gstAmount = 460.0;
      _totalAmount = 4580.0;
      _approvedBy = 'Admin User';
      _approvedAt = '2024-06-02';
      _supplierName = 'AgriTech Suppliers Ltd.';
      _driverName = 'Raju Yadav';
      _vehicleNumber = 'TS09 AB 1234';
      _paymentReference = 'PAY-1700000000000';
      _items = [
        {
          'product_name': 'DAP Fertilizer',
          'quantity': 2,
          'price_per_unit': 1200.0,
          'total_price': 2400.0,
        },
        {
          'product_name': 'Urea',
          'quantity': 3,
          'price_per_unit': 580.0,
          'total_price': 1740.0,
        },
      ];
      _loading = false;
    });
  }

  Future<void> _loadOrder() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Fetch order row
      final order = await _supabase
          .from('orders')
          .select()
          .eq('id', widget.orderId)
          .maybeSingle();

      if (order == null) {
        setState(() {
          _error = 'Order not found.';
          _loading = false;
        });
        return;
      }

      // Fetch item rows
      final itemRows = await _supabase
          .from('order_items')
          .select('product_name, quantity, price_per_unit, total_price')
          .eq('order_id', widget.orderId);

      // Parse notes JSON
      final notes = order['notes']?.toString() ?? '';
      String? approvedBy, approvedAt, supplierName, driverName, vehicleNumber;
      if (notes.isNotEmpty) {
        approvedBy = RegExp(
          r'"approved_by":"([^"]+)"',
        ).firstMatch(notes)?.group(1);
        approvedAt = RegExp(
          r'"approved_at":"([^"]+)"',
        ).firstMatch(notes)?.group(1);
        final rawSupplier = RegExp(
          r'"supplier_name":"([^"]*)"',
        ).firstMatch(notes)?.group(1);
        supplierName = (rawSupplier?.isNotEmpty == true) ? rawSupplier : null;
        driverName = RegExp(r'"driver":"([^"]*)"').firstMatch(notes)?.group(1);
        vehicleNumber = RegExp(
          r'"vehicle":"([^"]*)"',
        ).firstMatch(notes)?.group(1);
      }

      if (mounted) {
        final smeApprovedBy = order['sme_approved_by']?.toString();
        final smeApprovedAt = order['sme_approved_at']?.toString();
        final adminApprovedBy = order['admin_approved_by']?.toString();
        final adminApprovedAt = order['admin_approved_at']?.toString();
        final supplierApprovedBy = order['supplier_approved_by']?.toString();
        final dispatchedAt = order['dispatched_at']?.toString();
        final approvalTs =
            adminApprovedAt ??
            dispatchedAt ??
            order['payment_completed_at']?.toString() ??
            order['supplier_approved_at']?.toString() ??
            smeApprovedAt ??
            approvedAt ??
            '';
        final formattedApprovalTs = approvalTs.isEmpty
            ? null
            : _fmtIso(approvalTs);

        // Check for active delivery tracking session when dispatched
        bool activeTracking = false;
        if ((order['status']?.toString() ?? '') == 'dispatched') {
          try {
            final trackingRow = await _supabase
                .from('delivery_tracking_sessions')
                .select('id')
                .eq('order_id', widget.orderId)
                .eq('status', 'in_transit')
                .limit(1)
                .maybeSingle();
            activeTracking = trackingRow != null;
          } catch (_) {}
        }

        setState(() {
          _status = order['status']?.toString() ?? 'pending';
          _createdAt = _fmtIso(order['created_at']?.toString() ?? '');
          _subtotal = (order['subtotal'] as num?)?.toDouble() ?? 0;
          _gstAmount = (order['gst_amount'] as num?)?.toDouble() ?? 0;
          _totalAmount = (order['total_amount'] as num?)?.toDouble() ?? 0;
          _approvedBy =
              adminApprovedBy ??
              supplierApprovedBy ??
              smeApprovedBy ??
              approvedBy;
          _approvedAt = formattedApprovalTs;
          _supplierName = supplierName ?? supplierApprovedBy;
          _driverName = driverName;
          _vehicleNumber = vehicleNumber;
          _paymentReference = order['payment_reference']?.toString();
            _paymentReceiptUrl = order['payment_receipt_url']?.toString();
          _items = (itemRows as List)
              .map((r) => Map<String, dynamic>.from(r))
              .toList();
          _hasActiveTracking = activeTracking;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  // --- Step index helpers ----------------------------------------------------

  int get _currentStep {
    switch (_status) {
      case 'pending':
        return 0;
      case 'confirmed':
        return 3;
      case 'sme_approved':
        return 1;
      case 'payment_completed':
        return 2;
      case 'admin_approved':
      case 'supplier_approved':
        return 3;
      case 'dispatched':
      case 'shipped':
        return 4;
      case 'delivered':
        return 5;
      case 'cancelled':
        return -1;
      default:
        return 0;
    }
  }

  bool _stepDone(int step) => _currentStep >= step && _currentStep >= 0;

  // --- Build -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(context),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Colors.red,
                        ),
                        const SizedBox(height: 12),
                        TextLocalized(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: _loadOrder,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _green,
                          ),
                          child: const TextLocalized(
                            'Retry',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              Expanded(
                child: RefreshIndicator(
                  onRefresh: widget.isDemo ? () async {} : _loadOrder,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildStatusStepper(),
                      const SizedBox(height: 16),
                      _buildItemsCard(),
                      const SizedBox(height: 16),
                      _buildAmountCard(),
                      if (!widget.isDemo &&
                          (_status == 'sme_approved' ||
                            _status == 'payment_completed')) ...[
                        const SizedBox(height: 16),
                        _buildPaymentCard(),
                      ],
                      if (!widget.isDemo &&
                          _status == 'dispatched' &&
                          _hasActiveTracking) ...[
                        const SizedBox(height: 16),
                        _buildLiveTrackingCard(),
                      ],
                      if (_approvedBy != null) ...[
                        const SizedBox(height: 16),
                        _buildApprovalCard(),
                      ],
                      if (_supplierName != null || _driverName != null) ...[
                        const SizedBox(height: 16),
                        _buildDispatchCard(),
                      ],
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // --- Header ----------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    return Container(
      color: _status == 'cancelled' ? Colors.red[700] : _green,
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
                TextLocalized(
                  widget.displayId,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (_createdAt.isNotEmpty)
                  TextLocalized(
                    'Placed on $_createdAt',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
          _headerBadge(),
        ],
      ),
    );
  }

  Widget _headerBadge() {
    final label = _statusLabel(_status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white54),
      ),
      child: TextLocalized(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // --- 4-Step Progress Stepper ----------------------------------------------

  Widget _buildStatusStepper() {
    if (_status == 'cancelled') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.red[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.red.shade200),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cancel_outlined, color: Colors.red, size: 22),
            SizedBox(width: 8),
            TextLocalized(
              'This order was cancelled.',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      );
    }

    final paymentDetail = _status == 'payment_completed'
        ? (_paymentReceiptUrl?.trim().isNotEmpty == true
              ? 'Payment receipt uploaded'
              : 'Payment completed')
        : null;
    final steps = [
      _StepData(
        label: 'Placed',
        icon: Icons.receipt_long_outlined,
        detail: _createdAt.isNotEmpty ? 'Order placed $_createdAt' : null,
      ),
      _StepData(
        label: 'SME',
        icon: Icons.verified_user_outlined,
        detail: _status == 'sme_approved' ? 'SME approved your order' : null,
      ),
      _StepData(
        label: 'Payment',
        icon: Icons.payments_outlined,
        detail: paymentDetail,
      ),
      _StepData(
        label: 'Admin',
        icon: Icons.admin_panel_settings_outlined,
        detail: _status == 'admin_approved' || _status == 'supplier_approved'
            ? 'Admin approved and routed to supplier'
            : null,
      ),
      _StepData(
        label: 'Dispatched',
        icon: Icons.local_shipping_outlined,
        detail: _vehicleNumber != null ? 'Vehicle: $_vehicleNumber' : null,
      ),
      _StepData(
        label: 'Delivered',
        icon: Icons.home_outlined,
        detail: _status == 'delivered' ? 'Order delivered' : null,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TextLocalized(
            'Order Progress',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                _stepCircle(i, steps[i]),
                if (i < steps.length - 1) _stepConnector(i),
              ],
            ],
          ),
          const SizedBox(height: 12),
          // Labels row
          Row(
            children: [
              for (int i = 0; i < steps.length; i++) ...[
                Expanded(
                  child: TextLocalized(
                    steps[i].label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: _stepDone(i)
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: _stepDone(i) ? _green : const Color(0xFF9E9E9E),
                    ),
                  ),
                ),
              ],
            ],
          ),
          // Current step detail text
          if (_currentStep >= 0 &&
              _currentStep < steps.length &&
              steps[_currentStep].detail != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextLocalized(
                steps[_currentStep].detail!,
                style: const TextStyle(fontSize: 12, color: _green),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // --- Payment Card ---------------------------------------------------------

  Widget _buildPaymentCard() {
    if (_status == 'sme_approved') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBAE6FD)),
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
            const Row(
              children: [
                Icon(Icons.payments_outlined, size: 18, color: _green),
                SizedBox(width: 8),
                TextLocalized(
                  'Payment Pending',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const TextLocalized(
              'Upload your payment receipt to move this order to Payment Done.',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _uploadingReceipt ? null : _uploadPaymentReceipt,
                icon: _uploadingReceipt
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.upload_file_outlined, size: 18),
                label: TextLocalized(
                  _uploadingReceipt
                      ? 'Uploading Receipt...'
                      : 'Upload Payment Receipt',
                ),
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
          ],
        ),
      );
    }

    if (_status == 'payment_completed') {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFBBF7D0)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _green.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check_circle_outline, color: _green),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TextLocalized(
                    'Payment Done',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      color: _green,
                    ),
                  ),
                  TextLocalized(
                    _paymentReceiptUrl?.trim().isNotEmpty == true
                        ? 'Receipt uploaded successfully.'
                        : 'Payment completed.',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF374151),
                    ),
                  ),
                  if (_paymentReference?.trim().isNotEmpty == true)
                    TextLocalized(
                      'Ref: $_paymentReference',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                ],
              ),
            ),
            if (_paymentReceiptUrl?.trim().isNotEmpty == true)
              TextButton.icon(
                onPressed: () => _showReceiptPreview(_paymentReceiptUrl!),
                icon: const Icon(Icons.remove_red_eye_outlined, size: 18),
                label: const TextLocalized('View Receipt'),
                style: TextButton.styleFrom(foregroundColor: _green),
              ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _uploadPaymentReceipt() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2048,
    );

    if (pickedFile == null) return;

    if (!mounted) return;
    setState(() => _uploadingReceipt = true);

    try {
      final bytes = await pickedFile.readAsBytes();
      final extFromName = p.extension(pickedFile.name);
      final fileExtension = extFromName.isEmpty ? 'jpg' : extFromName;

      await PaymentService().markPaymentCompletedWithReceipt(
        orderId: widget.orderId,
        receiptBytes: bytes,
        fileExtension: fileExtension,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: TextLocalized('Payment receipt uploaded successfully.'),
          backgroundColor: _green,
        ),
      );
      await _loadOrder();
    } catch (e) {
      if (mounted) {
        final errorText = e.toString();
        String message;
        if (errorText.contains('Payment receipt storage is not configured')) {
          message =
              'Payment receipt storage is not configured in Supabase. Please contact admin to run storage setup migration.';
        } else if (errorText.contains('Payment receipt upload is blocked by Supabase storage policy')) {
          message =
              'Receipt upload is blocked by Supabase policy. Please run the storage policy migration and try again.';
        } else if (errorText.contains('Orders schema is outdated')) {
          message =
              'Orders schema is outdated. Please contact admin to run the approval workflow migration.';
        } else {
          message = 'Failed to upload receipt. Please try again.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized(message),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _uploadingReceipt = false);
      }
    }
  }

  void _showReceiptPreview(String receiptUrl) {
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
                  const Expanded(
                    child: TextLocalized(
                      'Payment Receipt',
                      style: TextStyle(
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
                  maxHeight: MediaQuery.of(context).size.height * 0.65,
                ),
                child: InteractiveViewer(
                  child: Image.network(
                    receiptUrl,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Padding(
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

  Widget _stepCircle(int index, _StepData step) {
    final done = _stepDone(index);
    final current = _currentStep == index;
    return Expanded(
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? _green : const Color(0xFFE0E0E0),
              border: current ? Border.all(color: _green, width: 2.5) : null,
            ),
            child: Icon(
              done ? Icons.check : step.icon,
              color: done ? Colors.white : const Color(0xFFBDBDBD),
              size: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepConnector(int index) {
    final filled = _currentStep > index;
    return Expanded(
      flex: 2,
      child: Container(
        height: 3,
        color: filled ? _green : const Color(0xFFE0E0E0),
      ),
    );
  }

  // --- Items Card ------------------------------------------------------------

  Widget _buildItemsCard() {
    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined, size: 18, color: _green),
              const SizedBox(width: 8),
              TextLocalized(
                'Order Items (${_items.length})',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_items.isEmpty)
            const TextLocalized(
              'No item details available.',
              style: TextStyle(color: Color(0xFF9E9E9E), fontSize: 13),
            )
          else
            for (final item in _items) ...[
              _itemRow(item),
              if (item != _items.last)
                const Divider(height: 16, color: Color(0xFFF0F0F0)),
            ],
        ],
      ),
    );
  }

  Widget _itemRow(Map<String, dynamic> item) {
    final name = item['product_name']?.toString() ?? 'Unknown';
    final qty = (item['quantity'] as num?)?.toInt() ?? 1;
    final ppu = (item['price_per_unit'] as num?)?.toDouble() ?? 0;
    final total = (item['total_price'] as num?)?.toDouble() ?? (qty * ppu);
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          margin: const EdgeInsets.only(right: 10),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _green,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextLocalized(
                name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              TextLocalized(
                '₹${ppu.toStringAsFixed(0)} × $qty',
                style: const TextStyle(fontSize: 12, color: Color(0xFF9E9E9E)),
              ),
            ],
          ),
        ),
        TextLocalized(
          '₹${total.toStringAsFixed(0)}',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Color(0xFF212121),
          ),
        ),
      ],
    );
  }

  // --- Amount Card -----------------------------------------------------------

  Widget _buildAmountCard() {
    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.receipt_outlined, size: 18, color: _green),
              SizedBox(width: 8),
              TextLocalized(
                'Bill Summary',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _amountRow(
            'Subtotal',
            '₹${_subtotal.toStringAsFixed(0)}',
            isSubtle: true,
          ),
          const SizedBox(height: 4),
          _amountRow(
            'GST (18%)',
            '₹${_gstAmount.toStringAsFixed(0)}',
            isSubtle: true,
          ),
          const Divider(height: 16, color: Color(0xFFF0F0F0)),
          _amountRow(
            'Total Amount',
            '₹${_totalAmount.toStringAsFixed(0)}',
            isBold: true,
            color: _green,
          ),
        ],
      ),
    );
  }

  Widget _amountRow(
    String label,
    String value, {
    bool isSubtle = false,
    bool isBold = false,
    Color? color,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextLocalized(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isSubtle ? const Color(0xFF9E9E9E) : const Color(0xFF212121),
          ),
        ),
        TextLocalized(
          value,
          style: TextStyle(
            fontSize: isBold ? 16 : 13,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: color ?? const Color(0xFF212121),
          ),
        ),
      ],
    );
  }

  // --- Approval Info Card ----------------------------------------------------

  Widget _buildApprovalCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBBF7D0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _green.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.verified_outlined, color: _green, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TextLocalized(
                  'Order Approved',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: _green,
                  ),
                ),
                if (_approvedBy != null)
                  TextLocalized(
                    'Approved by: $_approvedBy',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF374151),
                    ),
                  ),
                if (_approvedAt != null)
                  TextLocalized(
                    'Date: $_approvedAt',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                if (_supplierName != null)
                  TextLocalized(
                    'Assigned to: $_supplierName',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF374151),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- Live Tracking Card ---------------------------------------------------

  Widget _buildLiveTrackingCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF2E9B33)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2E9B33).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.location_on, color: Colors.white, size: 20),
              SizedBox(width: 8),
              TextLocalized(
                'Delivery Partner is on the way!',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const TextLocalized(
            'Your delivery partner has started the trip. Track them live on the map.',
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      LiveTrackingScreen(orderId: widget.orderId),
                ),
              ),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const TextLocalized('Watch Live on Map'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF2E9B33),
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Dispatch/Delivery Info Card ------------------------------------------

  Widget _buildDispatchCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBFDBFE)),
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
          const Row(
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 18,
                color: Color(0xFF1565C0),
              ),
              SizedBox(width: 8),
              TextLocalized(
                'Dispatch Details',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF1565C0),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_supplierName != null)
            _infoRow(Icons.store_outlined, 'Supplier', _supplierName!),
          if (_driverName != null)
            _infoRow(Icons.person_outlined, 'Driver', _driverName!),
          if (_vehicleNumber != null)
            _infoRow(Icons.directions_car_outlined, 'Vehicle', _vehicleNumber!),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: const Color(0xFF6B7280)),
          const SizedBox(width: 8),
          TextLocalized(
            '$label: ',
            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          Expanded(
            child: TextLocalized(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF212121),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- Helpers --------------------------------------------------------------

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Approved';
      case 'sme_approved':
        return 'SME Approved';
      case 'payment_completed':
        return 'Payment Done';
      case 'admin_approved':
        return 'Admin Approved';
      case 'supplier_approved':
        return 'Supplier Approved';
      case 'dispatched':
      case 'shipped':
        return 'Dispatched';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status;
    }
  }

  String _fmtIso(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return '${dt.day.toString().padLeft(2, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.year}';
    } catch (_) {
      return iso;
    }
  }
}

class _StepData {
  final String label;
  final IconData icon;
  final String? detail;
  const _StepData({required this.label, required this.icon, this.detail});
}
