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
