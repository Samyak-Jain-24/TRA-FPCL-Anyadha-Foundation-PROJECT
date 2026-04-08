import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Status helpers (shared by TrackOrdersScreen and OrderDetailScreen)
// ---------------------------------------------------------------------------

const Set<String> kActiveOrderStatuses = {
  'pending',
  'confirmed',
  'sme_approved',
  'payment_completed',
  'admin_approved',
  'supplier_approved',
  'dispatched',
  'shipped',
};

/// Human-readable label for a given order status string.
String orderStatusLabel(String status) {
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

/// Colour used for the status badge background.
Color orderStatusColor(String status) {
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
      return const Color(0xFF2E9B33);
    case 'cancelled':
      return const Color(0xFFD32F2F);
    default:
      return const Color(0xFF9E9E9E);
  }
}

/// 0.0–1.0 progress value for the order progress bar.
double orderProgress(String status) {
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

// ---------------------------------------------------------------------------
// Date helpers
// ---------------------------------------------------------------------------

/// Formats an ISO 8601 date string to `DD-MM-YYYY`.
/// Returns the original string if parsing fails.
String formatOrderDate(String iso) {
  try {
    final dt = DateTime.parse(iso);
    return '${dt.day.toString().padLeft(2, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.year}';
  } catch (_) {
    return iso;
  }
}

// ---------------------------------------------------------------------------
// Amount formatting helper (used by EarningsScreen)
// ---------------------------------------------------------------------------

/// Formats a rupee amount compactly:
/// - ≥ 1,00,000 → `X.XL`
/// - ≥ 1,000    → `X.XK`
/// - otherwise  → integer string
String fmtAmount(double v) {
  if (v >= 100000) return '${((v / 100000) + 0.001).toStringAsFixed(1)}L';
  if (v >= 1000) return '${((v / 1000) + 0.01).toStringAsFixed(1)}K';
  return v.toStringAsFixed(0);
}
