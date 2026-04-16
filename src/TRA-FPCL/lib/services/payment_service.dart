import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Payment Service - Handles payment operations and refunds
/// 
/// This is a simplified payment service. In production, this would integrate
/// with actual payment gateways like Razorpay, Stripe, PayU, etc.
class PaymentService {
  static final PaymentService _instance = PaymentService._internal();
  factory PaymentService() => _instance;
  PaymentService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;
  static const List<String> _receiptBucketCandidates = [
    'payment-receipts',
    'payment_receipts',
  ];

  String _contentTypeForExtension(String extension) {
    switch (extension.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'application/octet-stream';
    }
  }

  String _normalizeExtension(String extension) {
    final trimmed = extension.trim().toLowerCase();
    if (trimmed.isEmpty) return 'jpg';
    return trimmed.startsWith('.') ? trimmed.substring(1) : trimmed;
  }

  bool _isOrdersSchemaCacheError(Object error, {String? missingColumn}) {
    final msg = error.toString();
    final isOrdersSchemaError =
        msg.contains("in the schema cache") && msg.contains("'orders'");
    if (!isOrdersSchemaError) return false;
    if (missingColumn == null) return true;
    return msg.contains("'$missingColumn'");
  }

  bool _isStatusConstraintErrorFor(Object error, String status) {
    final msg = error.toString().toLowerCase();
    return msg.contains('orders_status_check') &&
        msg.contains(status.toLowerCase());
  }

  Exception _approvalWorkflowMigrationException() => Exception(
    "Orders schema is outdated. Run SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql in Supabase SQL Editor, then execute: NOTIFY pgrst, 'reload schema';",
  );

  Exception _paymentReceiptStorageSetupException() => Exception(
    "Payment receipt storage is not configured. Create Supabase bucket 'payment-receipts' (public) and policies, or run SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql.",
  );

  Exception _paymentReceiptStoragePermissionException() => Exception(
    "Payment receipt upload is blocked by Supabase storage policy. Allow INSERT on bucket 'payment-receipts' for current role (anon/authenticated).",
  );

  bool _isBucketNotFoundError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('bucket not found') ||
        (msg.contains('storageexception') && msg.contains('statuscode: 404'));
  }

  bool _isStoragePermissionError(Object error) {
    final msg = error.toString().toLowerCase();
    return msg.contains('row-level security') ||
        msg.contains('new row violates row-level security policy') ||
        (msg.contains('storageexception') && msg.contains('statuscode: 401')) ||
        (msg.contains('storageexception') && msg.contains('statuscode: 403')) ||
        msg.contains('permission denied');
  }

  Future<String> _uploadReceiptToFirstAvailableBucket({
    required String objectPath,
    required Uint8List receiptBytes,
    required String normalizedExt,
  }) async {
    Object? lastBucketError;

    for (final bucket in _receiptBucketCandidates) {
      try {
        await _supabase.storage.from(bucket).uploadBinary(
          objectPath,
          receiptBytes,
          fileOptions: FileOptions(
            contentType: _contentTypeForExtension(normalizedExt),
            upsert: false,
          ),
        );
        return bucket;
      } catch (e) {
        if (_isBucketNotFoundError(e)) {
          lastBucketError = e;
          continue;
        }
        rethrow;
      }
    }

    if (lastBucketError != null) {
      throw _paymentReceiptStorageSetupException();
    }
    throw Exception('Payment receipt upload failed: no storage bucket available.');
  }

  /// Process payment for an order (Stage 2 - after SME approval)
  /// Returns payment reference on success
  Future<String> processPayment({
    required String orderId,
    required double amount,
    required String raeUid,
  }) async {
    try {
      // Simulate payment processing delay
      await Future.delayed(const Duration(seconds: 1));

      // Generate payment reference
      final paymentReference = 'PAY-${DateTime.now().millisecondsSinceEpoch}';

      // Update order with payment completion
      await _supabase.from('orders').update({
        'status': 'payment_completed',
        'payment_status': 'completed',
        'payment_completed_at': DateTime.now().toIso8601String(),
        'payment_reference': paymentReference,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);

      return paymentReference;
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'payment_completed_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_reference') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_status') ||
          _isStatusConstraintErrorFor(e, 'payment_completed')) {
        throw _approvalWorkflowMigrationException();
      }
      throw Exception('Payment processing failed: $e');
    }
  }

  /// Initiate refund for a cancelled order
  /// This would typically call the payment gateway's refund API
  Future<String> initiateRefund({
    required String orderId,
    required String originalPaymentReference,
    required double amount,
    required String reason,
  }) async {
    try {
      // Simulate refund processing delay
      await Future.delayed(const Duration(seconds: 1));

      // Generate refund reference
      final refundReference = 'REF-${DateTime.now().millisecondsSinceEpoch}';

      // In production, make API call to payment gateway:
      // - Razorpay: razorpay.payments.refund(paymentId, amount)
      // - Stripe: stripe.refunds.create(payment_intent: paymentIntent)
      
      // Update order with refund initiation
      await _supabase.from('orders').update({
        'refund_status': 'pending',
        'refund_initiated_at': DateTime.now().toIso8601String(),
        'refund_reference': refundReference,
        'refund_reason': reason,
        'payment_status': 'refunded',
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);

      // Simulate successful refund completion (in production, wait for webhook)
      await _completeRefund(orderId, refundReference);

      return refundReference;
    } catch (e) {
      // Mark refund as failed
      await _supabase.from('orders').update({
        'refund_status': 'failed',
        'refund_reason': 'Refund failed: $e',
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);
      
      throw Exception('Refund processing failed: $e');
    }
  }

  /// Mark refund as completed (called by webhook or after confirmation)
  Future<void> _completeRefund(String orderId, String refundReference) async {
    await Future.delayed(const Duration(seconds: 2)); // Simulate processing

    await _supabase.from('orders').update({
      'refund_status': 'completed',
      'refund_completed_at': DateTime.now().toIso8601String(),
      'refund_reference': refundReference,
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', orderId);
  }

  /// Check if order needs refund (has completed payment)
  Future<bool> needsRefund(String orderId) async {
    try {
      final order = await _supabase
          .from('orders')
          .select('payment_status')
          .eq('id', orderId)
          .maybeSingle();

      return order?['payment_status']?.toString() == 'completed';
    } catch (e) {
      return false;
    }
  }

  /// Get refund status for an order
  Future<Map<String, dynamic>?> getRefundStatus(String orderId) async {
    try {
      final order = await _supabase
          .from('orders')
          .select('''
            refund_status,
            refund_initiated_at,
            refund_completed_at,
            refund_reference,
            refund_reason
          ''')
          .eq('id', orderId)
          .maybeSingle();

      return order;
    } catch (e) {
      return null;
    }
  }

  /// Simulate marking payment as completed (for testing)
  Future<void> markPaymentCompleted(
    String orderId,
    {String? customReference}
  ) async {
    final paymentReference = customReference ?? 'PAY-${DateTime.now().millisecondsSinceEpoch}';

    try {
      await _supabase.from('orders').update({
        'status': 'payment_completed',
        'payment_status': 'completed',
        'payment_completed_at': DateTime.now().toIso8601String(),
        'payment_reference': paymentReference,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'payment_completed_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_reference') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_status') ||
          _isStatusConstraintErrorFor(e, 'payment_completed')) {
        throw _approvalWorkflowMigrationException();
      }
      rethrow;
    }
  }

  /// Upload a payment receipt and mark payment as completed (RAE flow).
  Future<void> markPaymentCompletedWithReceipt({
    required String orderId,
    required Uint8List receiptBytes,
    required String fileExtension,
  }) async {
    final normalizedExt = _normalizeExtension(fileExtension);
    final raeUid = _supabase.auth.currentUser?.id ?? 'unknown-user';
    final fileName =
        'receipt-${DateTime.now().millisecondsSinceEpoch}.$normalizedExt';
    final objectPath = p.join(raeUid, orderId, fileName).replaceAll('\\', '/');

    try {
      final uploadBucket = await _uploadReceiptToFirstAvailableBucket(
        objectPath: objectPath,
        receiptBytes: receiptBytes,
        normalizedExt: normalizedExt,
      );

      final paymentReference = 'PAY-${DateTime.now().millisecondsSinceEpoch}';
      final receiptUrl = _supabase.storage
          .from(uploadBucket)
          .getPublicUrl(objectPath);

      await _supabase.from('orders').update({
        'status': 'payment_completed',
        'payment_status': 'completed',
        'payment_completed_at': DateTime.now().toIso8601String(),
        'payment_reference': paymentReference,
        'payment_receipt_url': receiptUrl,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', orderId);
    } catch (e) {
      if (_isOrdersSchemaCacheError(e, missingColumn: 'payment_completed_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_reference') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_receipt_url') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'payment_status') ||
          _isStatusConstraintErrorFor(e, 'payment_completed')) {
        throw _approvalWorkflowMigrationException();
      }
      if (_isBucketNotFoundError(e)) {
        throw _paymentReceiptStorageSetupException();
      }
      if (_isStoragePermissionError(e)) {
        throw _paymentReceiptStoragePermissionException();
      }
      throw Exception('Payment receipt upload failed: $e');
    }
  }

  /// For testing: Get orders that need payment
  Future<List<Map<String, dynamic>>> getOrdersPendingPayment() async {
    try {
      final orders = await _supabase
          .from('orders')
          .select('id, rae_uid, total_amount, sme_approved_at')
          .eq('status', 'sme_approved')
          .order('sme_approved_at', ascending: false);

      return (orders as List).map((o) => Map<String, dynamic>.from(o)).toList();
    } catch (e) {
      return [];
    }
  }
}
