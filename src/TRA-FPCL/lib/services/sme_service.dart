import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'fcm_sender_service.dart';

/// Model for a single conversation entry
class ConversationItem {
  final String id;
  final String raeUid;
  final String? smeUid; // Nullable for pending requests
  final String raeName;
  final String raeCode;
  final String raeDistrict;
  final String status; // 'pending' | 'active' | 'resolved'
  final String lastMessage;
  final DateTime lastMessageAt;
  final int unreadCount;
  final bool isResolved;

  ConversationItem({
    required this.id,
    required this.raeUid,
    this.smeUid,
    required this.raeName,
    required this.raeCode,
    required this.raeDistrict,
    required this.status,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.unreadCount,
    required this.isResolved,
  });

  factory ConversationItem.fromMap(Map<String, dynamic> map) {
    return ConversationItem(
      id: map['id']?.toString() ?? '',
      raeUid: map['rae_uid']?.toString() ?? '',
      smeUid: map['sme_uid']?.toString(),
      raeName: map['rae_name']?.toString() ?? '',
      raeCode: map['rae_code']?.toString() ?? '',
      raeDistrict: map['rae_district']?.toString() ?? '',
      status: map['status']?.toString() ?? 'pending',
      lastMessage: map['last_message']?.toString() ?? '',
      lastMessageAt:
          DateTime.tryParse(map['last_message_at']?.toString() ?? '') ??
          DateTime.now(),
      unreadCount: (map['unread_count'] as num?)?.toInt() ?? 0,
      isResolved: map['is_resolved'] as bool? ?? false,
    );
  }

  // Helper method to check if conversation is pending
  bool get isPending => status == 'pending';

  // Helper method to check if conversation is active
  bool get isActive => status == 'active';
}

/// Model for an issue / complaint
class IssueItem {
  final String id;
  final String raeUid;
  final String smeUid;
  final String raeName;
  final String title;
  final String description;
  final String status; // 'open' | 'resolved'
  final String priority; // 'high' | 'medium' | 'low'
  final DateTime createdAt;

  IssueItem({
    required this.id,
    required this.raeUid,
    required this.smeUid,
    required this.raeName,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.createdAt,
  });

  factory IssueItem.fromMap(Map<String, dynamic> map) {
    return IssueItem(
      id: map['id']?.toString() ?? '',
      raeUid: map['rae_uid']?.toString() ?? '',
      smeUid: map['sme_uid']?.toString() ?? '',
      raeName: map['rae_name']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      status: map['status']?.toString() ?? 'open',
      priority: map['priority']?.toString() ?? 'medium',
      createdAt:
          DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Model for dashboard stat cards
class SmeDashboardStats {
  final int activeRaes;
  final int openChats;
  final int resolvedIssues;
  final int districtOrders;

  const SmeDashboardStats({
    this.activeRaes = 0,
    this.openChats = 0,
    this.resolvedIssues = 0,
    this.districtOrders = 0,
  });
}

/// Model for activity log (honorarium calculation)
class SmeActivityLog {
  final int chatsResolved;
  final int issuesHandled;
  final int raesMentored;

  const SmeActivityLog({
    this.chatsResolved = 0,
    this.issuesHandled = 0,
    this.raesMentored = 0,
  });
}

/// Model for district performance overview
class SmeDistrictPerformance {
  final int totalOrdersThisMonth;
  final int activeRaes;
  final int totalRaes;
  final int villagesCovered;
  final int farmersServed;

  const SmeDistrictPerformance({
    this.totalOrdersThisMonth = 0,
    this.activeRaes = 0,
    this.totalRaes = 50,
    this.villagesCovered = 0,
    this.farmersServed = 0,
  });
}

/// Model for an onboarded RAE entry
class OnboardedRae {
  final String uid;
  final String name;
  final String phone;
  final String village;
  final String mandal;
  final String district;
  final String? email;
  final DateTime createdAt;

  OnboardedRae({
    required this.uid,
    required this.name,
    required this.phone,
    required this.village,
    required this.mandal,
    required this.district,
    this.email,
    required this.createdAt,
  });

  factory OnboardedRae.fromMap(Map<String, dynamic> map) {
    return OnboardedRae(
      uid: map['uid']?.toString() ?? '',
      name: map['name']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      village: map['village']?.toString() ?? '',
      mandal: map['mandal']?.toString() ?? '',
      district: map['district']?.toString() ?? '',
      email: map['email']?.toString(),
      createdAt:
          DateTime.tryParse(map['created_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

/// Service for all SME (District Advisor) dashboard data
class SmeService {
  static final SmeService _instance = SmeService._internal();
  factory SmeService() => _instance;
  SmeService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  static const String _approvalWorkflowMigrationMessage =
      "Orders schema is outdated. Run SUPABASE_MIGRATION_APPROVAL_WORKFLOW.sql in Supabase SQL Editor, then execute: NOTIFY pgrst, 'reload schema';";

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

  // -----------------------------------------------------------------------
  // Stat Cards
  // -----------------------------------------------------------------------

  /// Fetch all 4 stat card numbers for the dashboard header grid.
  Future<SmeDashboardStats> getDashboardStats(String smeUid) async {
    try {
      // Fetch current profile-backed RAEs, conversations, issues, and orders in parallel.
      final results = await Future.wait([
        _supabase
            .from('profiles')
            .select('uid')
            .eq('onboarded_by', smeUid)
            .ilike('role', 'rae'),
        _supabase
            .from('conversations')
            .select('id')
            .eq('sme_uid', smeUid)
            .eq('is_resolved', false),
        _supabase
            .from('issues')
            .select('id')
            .eq('sme_uid', smeUid)
            .eq('status', 'resolved'),
        _supabase.from('orders').select('id').eq('sme_uid', smeUid),
      ]);

      final raeProfiles = results[0] as List;
      final openChats = (results[1] as List).length;
      final resolvedIssues = (results[2] as List).length;
      final districtOrders = (results[3] as List).length;

      final raeUids = raeProfiles
          .map((p) => p['uid']?.toString() ?? '')
          .where((u) => u.isNotEmpty)
          .toSet();
      final activeRaes = raeUids.length;

      return SmeDashboardStats(
        activeRaes: activeRaes,
        openChats: openChats,
        resolvedIssues: resolvedIssues,
        districtOrders: districtOrders,
      );
    } catch (e) {
      debugPrint('⚠️ SmeService.getDashboardStats error: $e');
      return const SmeDashboardStats();
    }
  }

  // -----------------------------------------------------------------------
  // Conversations Stream (realtime)
  // -----------------------------------------------------------------------

  /// Stream of conversations for this SME, newest first.
  /// Only returns active conversations (not pending requests).
  Stream<List<ConversationItem>> conversationsStream(String smeUid) {
    return _supabase.from('conversations').stream(primaryKey: ['id']).map((
      rows,
    ) {
      final filtered = rows.where((r) {
        return r['sme_uid'] == smeUid && r['status'] == 'active';
      }).toList();
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['last_message_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['last_message_at'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      return filtered.map(ConversationItem.fromMap).toList();
    });
  }

  /// Count of conversations with unread messages
  int countUnread(List<ConversationItem> conversations) {
    return conversations.where((c) => c.unreadCount > 0).length;
  }

  /// Stream of pending advisory requests for this SME's district
  Stream<List<ConversationItem>> pendingRequestsStream(String smeDistrict) {
    return _supabase.from('conversations').stream(primaryKey: ['id']).map((
      rows,
    ) {
      final filtered = rows.where((r) {
        return r['status'] == 'pending' && r['rae_district'] == smeDistrict;
      }).toList();

      // Sort by creation time, newest first
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });

      return filtered.map(ConversationItem.fromMap).toList();
    });
  }

  /// Accept a pending advisory request (assign SME and activate conversation)
  Future<void> acceptAdvisoryRequest({
    required String conversationId,
    required String smeUid,
  }) async {
    // Update conversation with SME assignment and status change
    await _supabase
        .from('conversations')
        .update({'sme_uid': smeUid, 'status': 'active'})
        .eq('id', conversationId)
        .eq(
          'status',
          'pending',
        ); // Only update if still pending (race condition protection)
  }

  // -----------------------------------------------------------------------
  // Issues Stream (realtime)
  // -----------------------------------------------------------------------

  /// Stream of recent issues for this SME, newest first (capped at 5).
  Stream<List<IssueItem>> issuesStream(String smeUid) {
    return _supabase.from('issues').stream(primaryKey: ['id']).map((rows) {
      final filtered = rows.where((r) => r['sme_uid'] == smeUid).toList();
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      return filtered.take(5).map(IssueItem.fromMap).toList();
    });
  }

  // -----------------------------------------------------------------------
  // District Performance
  // -----------------------------------------------------------------------

  /// Fetch district performance overview. Falls back to sme_metrics table first,
  /// then computes from raw tables if no metrics row exists.
  Future<SmeDistrictPerformance> getDistrictPerformance(String smeUid) async {
    try {
      // Try sme_metrics table first (fast path)
      final metricsRow = await _supabase
          .from('sme_metrics')
          .select()
          .eq('sme_uid', smeUid)
          .maybeSingle();

      if (metricsRow != null) {
        // Count orders this month
        final now = DateTime.now();
        final monthStart = DateTime(now.year, now.month, 1).toIso8601String();
        final ordersThisMonth = await _supabase
            .from('orders')
            .select('id')
            .eq('sme_uid', smeUid)
            .gte('created_at', monthStart);

        return SmeDistrictPerformance(
          totalOrdersThisMonth: (ordersThisMonth as List).length,
          activeRaes: (metricsRow['active_raes'] as num?)?.toInt() ?? 0,
          totalRaes: (metricsRow['total_raes'] as num?)?.toInt() ?? 50,
          villagesCovered:
              (metricsRow['villages_covered'] as num?)?.toInt() ?? 0,
          farmersServed: (metricsRow['farmers_served'] as num?)?.toInt() ?? 0,
        );
      }

      // Fallback: compute from orders
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month, 1).toIso8601String();

      final ordersThisMonth = await _supabase
          .from('orders')
          .select('id, rae_uid')
          .eq('sme_uid', smeUid)
          .gte('created_at', monthStart);

      final activeRaeUids = (ordersThisMonth as List)
          .map((o) => o['rae_uid']?.toString() ?? '')
          .toSet()
          .where((uid) => uid.isNotEmpty)
          .length;

      return SmeDistrictPerformance(
        totalOrdersThisMonth: ordersThisMonth.length,
        activeRaes: activeRaeUids,
        totalRaes: 50,
        villagesCovered: 0,
        farmersServed: 0,
      );
    } catch (e) {
      debugPrint('⚠️ SmeService.getDistrictPerformance error: $e');
      return const SmeDistrictPerformance();
    }
  }

  // -----------------------------------------------------------------------
  // Activity Log (honorarium)
  // -----------------------------------------------------------------------

  /// Fetch activity log data for honorarium calculation.
  Future<SmeActivityLog> getActivityLog(String smeUid) async {
    try {
      final results = await Future.wait([
        // Chats resolved
        _supabase
            .from('conversations')
            .select('id')
            .eq('sme_uid', smeUid)
            .eq('is_resolved', true),
        // Issues handled (resolved)
        _supabase
            .from('issues')
            .select('id')
            .eq('sme_uid', smeUid)
            .eq('status', 'resolved'),
        // RAEs mentored (unique RAEs this SME has talked to)
        _supabase.from('conversations').select('rae_uid').eq('sme_uid', smeUid),
      ]);

      final chatsResolved = (results[0] as List).length;
      final issuesHandled = (results[1] as List).length;
      final allConvos = results[2] as List;
      final raesMentored = allConvos
          .map((c) => c['rae_uid']?.toString() ?? '')
          .toSet()
          .where((uid) => uid.isNotEmpty)
          .length;

      return SmeActivityLog(
        chatsResolved: chatsResolved,
        issuesHandled: issuesHandled,
        raesMentored: raesMentored,
      );
    } catch (e) {
      debugPrint('⚠️ SmeService.getActivityLog error: $e');
      return const SmeActivityLog();
    }
  }

  // -----------------------------------------------------------------------
  // Profile
  // -----------------------------------------------------------------------

  /// Fetch the SME's name and district from profiles table.
  Future<Map<String, String>> getSmeProfile(String uid) async {
    try {
      final row = await _supabase
          .from('profiles')
          .select('name, district')
          .eq('uid', uid)
          .maybeSingle();

      return {
        'name': row?['name']?.toString() ?? 'District Advisor',
        'district': row?['district']?.toString() ?? 'Hyderabad',
      };
    } on SocketException {
      return {'name': 'District Advisor', 'district': 'Hyderabad'};
    } catch (e) {
      debugPrint('⚠️ SmeService.getSmeProfile error: $e');
      return {'name': 'District Advisor', 'district': 'Hyderabad'};
    }
  }

  // -----------------------------------------------------------------------
  // Mutations
  // -----------------------------------------------------------------------

  /// Mark an issue as resolved.
  Future<void> resolveIssue(String issueId) async {
    try {
      await _supabase
          .from('issues')
          .update({
            'status': 'resolved',
            'updated_at': DateTime.now().toIso8601String(),
            'resolved_at': DateTime.now().toIso8601String(),
          })
          .eq('id', issueId);
    } catch (e) {
      throw Exception('Failed to resolve issue: $e');
    }
  }

  /// Mark a conversation as resolved and clear unread count.
  Future<void> markConversationRead(String conversationId) async {
    try {
      await _supabase
          .from('conversations')
          .update({'unread_count': 0, 'is_resolved': true})
          .eq('id', conversationId);
    } catch (e) {
      throw Exception('Failed to update conversation: $e');
    }
  }

  // -----------------------------------------------------------------------
  // RAE Onboarding
  // -----------------------------------------------------------------------

  /// Onboard (pre-register) a new RAE under this SME.
  /// Creates a profile entry with a generated uid until the RAE signs in.
  Future<void> onboardRae({
    required String smeUid,
    required String name,
    required String phone,
    required String village,
    required String mandal,
    required String district,
    required String email,
  }) async {
    final normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty) {
      throw Exception('Email is required.');
    }
    if (!normalizedEmail.contains('@') || !normalizedEmail.contains('.')) {
      throw Exception('Enter a valid email address.');
    }

    // Check if a profile with this phone already exists
    final existing = await _supabase
        .from('profiles')
        .select('uid')
        .eq('phone', phone)
        .maybeSingle();

    if (existing != null) {
      throw Exception('A user with this phone number already exists.');
    }

    final uid = 'pre_rae_${DateTime.now().millisecondsSinceEpoch}';
    await _supabase.from('profiles').insert({
      'uid': uid,
      'name': name,
      'phone': phone,
      'village': village,
      'mandal': mandal,
      'district': district,
      'email': normalizedEmail,
      'role': 'RAE',
      'onboarded_by': smeUid,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });

    try {
      final smeProfile = await _supabase
          .from('profiles')
          .select('name')
          .eq('uid', smeUid)
          .maybeSingle();

      final smeName = smeProfile?['name']?.toString() ?? 'District Advisor';

      await FCMSenderService.sendRaeOnboardingEmail(
        raeEmail: normalizedEmail,
        raeName: name,
        smeName: smeName,
        district: district,
      );
    } catch (emailError) {
      debugPrint('⚠️ SmeService.onboardRae email trigger error: $emailError');
    }
  }

  /// Stream of RAEs onboarded by this SME (realtime).
  Stream<List<OnboardedRae>> myRaesStream(String smeUid) {
    return _supabase.from('profiles').stream(primaryKey: ['uid']).map((rows) {
      final filtered = rows.where((r) {
        return r['onboarded_by'] == smeUid && r['role'] == 'RAE';
      }).toList();
      filtered.sort((a, b) {
        final dateA =
            DateTime.tryParse(a['created_at'] ?? '') ?? DateTime.now();
        final dateB =
            DateTime.tryParse(b['created_at'] ?? '') ?? DateTime.now();
        return dateB.compareTo(dateA);
      });
      return filtered.map(OnboardedRae.fromMap).toList();
    });
  }

  /// Fetch RAEs onboarded by this SME (one-shot).
  Future<List<OnboardedRae>> getMyRaes(String smeUid) async {
    try {
      final rows = await _supabase
          .from('profiles')
          .select()
          .eq('onboarded_by', smeUid)
          .eq('role', 'RAE')
          .order('created_at', ascending: false);
      return (rows as List).map((r) => OnboardedRae.fromMap(r)).toList();
    } catch (e) {
      debugPrint('⚠️ SmeService.getMyRaes error: $e');
      return [];
    }
  }

  /// Delete an onboarded RAE profile (only pre-registered ones).
  Future<void> deleteOnboardedRae(String raeUid) async {
    if (!raeUid.startsWith('pre_rae_')) {
      throw Exception('Cannot delete an RAE who has already signed in.');
    }
    await _supabase.from('profiles').delete().eq('uid', raeUid);
  }

  /// Update an onboarded RAE's details.
  Future<void> updateOnboardedRae({
    required String raeUid,
    required String name,
    required String phone,
    required String village,
    required String mandal,
    required String district,
    String? email,
  }) async {
    await _supabase
        .from('profiles')
        .update({
          'name': name,
          'phone': phone,
          'village': village,
          'mandal': mandal,
          'district': district,
          'email': email ?? '',
          'updated_at': DateTime.now().toIso8601String(),
        })
        .eq('uid', raeUid);
  }

  // -----------------------------------------------------------------------
  // Order Approval (SME Stage 1)
  // -----------------------------------------------------------------------

  /// Get pending orders from RAEs in this SME's district
  Future<List<dynamic>> getPendingOrdersForDistrict(String smeDistrict) async {
    try {
      final normalizedDistrict = smeDistrict.trim().toLowerCase();

      // Fetch RAE profiles with lenient role matching so historical/lowercase
      // values do not hide approvals from the SME dashboard.
      final raeProfiles = await _supabase
          .from('profiles')
          .select('uid, role, district')
          .inFilter('role', ['RAE', 'rae']);

      final raeUids = (raeProfiles as List)
          .where((p) {
            final district = (p['district']?.toString() ?? '')
                .trim()
                .toLowerCase();
            return district == normalizedDistrict;
          })
          .map((p) => p['uid'].toString())
          .where((uid) => uid.isNotEmpty)
          .toList();

      if (raeUids.isEmpty) return [];

      // Get pending orders from these RAEs
      final orders = await _supabase
          .from('orders')
          .select('id, rae_uid, status, total_amount, created_at')
          .eq('status', 'pending')
          .inFilter('rae_uid', raeUids)
          .order('created_at', ascending: false);

      return orders as List;
    } catch (e) {
      debugPrint('⚠️ SmeService.getPendingOrdersForDistrict error: $e');
      return [];
    }
  }

  /// Get number of pending orders for approval
  Future<int> getPendingOrdersCount(String smeDistrict) async {
    final orders = await getPendingOrdersForDistrict(smeDistrict);
    return orders.length;
  }

  /// Get RAE Profile snippet for order card UI
  Future<Map<String, dynamic>?> getRaeProfile(String raeUid) async {
    try {
      final raeProfile = await _supabase
          .from('profiles')
          .select('name, district')
          .eq('uid', raeUid)
          .maybeSingle();
      return raeProfile;
    } catch (e) {
      debugPrint('⚠️ getRaeProfile error: $e');
      return null;
    }
  }

  /// Get total item count for an order
  Future<int> getOrderItemsCount(String orderId) async {
    try {
      final itemsCount = await _supabase
          .from('order_items')
          .select('id')
          .eq('order_id', orderId);
      return (itemsCount as List).length;
    } catch (e) {
      debugPrint('⚠️ getOrderItemsCount error: $e');
      return 0;
    }
  }

  /// Approve an order (SME Stage)
  Future<void> approveOrder(
    String orderId,
    String smeUid,
    String smeName,
  ) async {
    final nowIso = DateTime.now().toIso8601String();
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'sme_approved',
            'sme_uid': smeUid,
            'sme_approved_by': smeName,
            'sme_approved_at': nowIso,
            'updated_at': nowIso,
          })
          .eq('id', orderId);
    } catch (e) {
      final missingSmeColumns =
          _isOrdersSchemaCacheError(e, missingColumn: 'sme_approved_at') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'sme_approved_by') ||
          _isOrdersSchemaCacheError(e, missingColumn: 'sme_uid');

      if (missingSmeColumns) {
        try {
          // Compatibility path for partially migrated schemas.
          await _supabase
              .from('orders')
              .update({'status': 'sme_approved', 'updated_at': nowIso})
              .eq('id', orderId);
          return;
        } catch (fallbackError) {
          if (_isStatusConstraintErrorFor(fallbackError, 'sme_approved') ||
              _isOrdersSchemaCacheError(fallbackError)) {
            throw Exception(_approvalWorkflowMigrationMessage);
          }
          throw Exception('Failed to approve order: $fallbackError');
        }
      }

      if (_isStatusConstraintErrorFor(e, 'sme_approved')) {
        throw Exception(_approvalWorkflowMigrationMessage);
      }

      throw Exception('Failed to approve order: $e');
    }
  }

  /// Reject/Cancel an order
  Future<void> rejectOrder(String orderId, String reason) async {
    try {
      await _supabase
          .from('orders')
          .update({
            'status': 'cancelled',
            'notes': reason,
            'updated_at': DateTime.now().toIso8601String(),
          })
          .eq('id', orderId);
    } catch (e) {
      throw Exception('Failed to reject order: $e');
    }
  }
}
