import 'package:flutter/foundation.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

/// FCM Notification Service using Firebase Cloud Functions
/// 
/// IMPORTANT: This uses Firebase Cloud Functions to send notifications
/// because the legacy FCM HTTP API has been deprecated.
/// 
/// Setup Instructions:
/// 1. Install Firebase CLI: npm install -g firebase-tools
/// 2. Run: firebase init functions
/// 3. Create Cloud Functions (see FCM_V1_MIGRATION_GUIDE.md)
/// 4. Deploy: firebase deploy --only functions
/// 5. Enable "Firebase Cloud Messaging API" in Google Cloud Console
class FCMSenderService {
  static final _functions = FirebaseFunctions.instance;
  static const _supabaseUrl = 'https://hwlwxzyrcaxjjlnnokxk.supabase.co';

  static Future<String?> _resolveFcmToken(String receiverUid) async {
    // 1) Primary lookup by UID
    final receiverProfile = await Supabase.instance.client
        .from('profiles')
        .select('uid, phone, fcm_token')
        .eq('uid', receiverUid)
        .maybeSingle();

    final directToken = receiverProfile?['fcm_token'] as String?;
    if (directToken != null && directToken.isNotEmpty) {
      return directToken;
    }

    // 2) Fallback: for stale conversation IDs (e.g., pre-registration UID),
    // find a newer profile with the same phone that has a valid token.
    final phone = receiverProfile?['phone']?.toString().trim() ?? '';
    if (phone.isNotEmpty) {
      final samePhone = await Supabase.instance.client
          .from('profiles')
          .select('uid, fcm_token, updated_at')
          .eq('phone', phone)
          .not('fcm_token', 'is', null)
          .order('updated_at', ascending: false)
          .limit(1)
          .maybeSingle();

      final fallbackToken = samePhone?['fcm_token'] as String?;
      if (fallbackToken != null && fallbackToken.isNotEmpty) {
        final mappedUid = samePhone?['uid']?.toString() ?? '';
        if (mappedUid.isNotEmpty && mappedUid != receiverUid) {
          debugPrint(
            'ℹ️ Chat token fallback used: conversation uid=$receiverUid mapped to uid=$mappedUid by phone',
          );
        }
        return fallbackToken;
      }
    }

    return null;
  }
  
  /// Send chat notification to user via Cloud Function
  static Future<void> sendChatNotification({
    required String receiverUid,
    required String senderName,
    required String message,
    required String conversationId,
  }) async {
    try {
      final fcmToken = await _resolveFcmToken(receiverUid);
      if (fcmToken == null || fcmToken.isEmpty) {
        debugPrint('⚠️ No FCM token found for user: $receiverUid');
        return;
      }
      
      // Call Supabase Edge Function to send notification
      final response = await http.post(
        Uri.parse('$_supabaseUrl/functions/v1/send-fcm-notification'),
        headers: {
          'Authorization': 'Bearer ${Supabase.instance.client.auth.currentSession?.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'fcmToken': fcmToken,
          'title': senderName,
          'body': message.length > 100 ? '${message.substring(0, 100)}...' : message,
          'data': {
            'type': 'chat_message',
            'conversation_id': conversationId,
            'sender_name': senderName,
          },
        }),
      );
      
      if (response.statusCode == 200) {
        debugPrint('✅ Chat notification sent via Supabase Edge Functions to uid=$receiverUid');
      } else {
        debugPrint('❌ Error sending chat notification: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error sending chat notification: $e');
    }
  }
  
  /// Send order dispatch notification to RAE
  static Future<void> sendOrderDispatchNotification({
    required String raeUid,
    required String orderId,
    required String productName,
  }) async {
    try {
      // Get RAE's FCM token
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('fcm_token, name')
          .eq('uid', raeUid)
          .maybeSingle();
      
      final fcmToken = profile?['fcm_token'] as String?;
      
      if (fcmToken == null || fcmToken.isEmpty) {
        debugPrint('⚠️ No FCM token found for RAE: $raeUid');
        return;
      }
      
      // Call Supabase Edge Function
      final response = await http.post(
        Uri.parse('$_supabaseUrl/functions/v1/send-fcm-notification'),
        headers: {
          'Authorization': 'Bearer ${Supabase.instance.client.auth.currentSession?.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'fcmToken': fcmToken,
          'title': 'Order Dispatched! 📦',
          'body': 'Your order for $productName has been dispatched.',
          'data': {
            'type': 'order_dispatched',
            'order_id': orderId,
          },
        }),
      );
      
      if (response.statusCode == 200) {
        debugPrint('✅ Order dispatch notification sent via Supabase Edge Functions');
      } else {
        debugPrint('❌ Error sending order dispatch notification: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error sending order dispatch notification: $e');
    }
  }
  
  /// Send advisory request notification to all district SMEs
  static Future<void> sendAdvisoryRequestNotification({
    required String raeUid,
    required String raeName,
    required String district,
    required String topic,
    required String conversationId,
  }) async {
    try {
      // Get all SMEs in the same district
      final smes = await Supabase.instance.client
          .from('profiles')
          .select('fcm_token')
          .eq('role', 'sme')
          .eq('district', district);
      
      if (smes.isEmpty) {
        debugPrint('⚠️ No SMEs found in district: $district');
        return;
      }
      
      // Extract FCM tokens
      final tokens = smes
          .map((s) => s['fcm_token'] as String?)
          .where((t) => t != null && t.isNotEmpty)
          .toList();
      
      if (tokens.isEmpty) {
        debugPrint('⚠️ No SMEs with FCM tokens in district: $district');
        return;
      }
      
      int successCount = 0;
      for (final token in tokens) {
        final response = await http.post(
          Uri.parse('$_supabaseUrl/functions/v1/send-fcm-notification'),
          headers: {
            'Authorization': 'Bearer ${Supabase.instance.client.auth.currentSession?.accessToken}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'fcmToken': token,
            'title': 'New Advisory Request 🔔',
            'body': '$raeName needs help: ${topic.length > 80 ? '${topic.substring(0, 80)}...' : topic}',
            'data': {
              'type': 'advisory_request',
              'conversation_id': conversationId,
              'rae_name': raeName,
              'district': district,
            },
          }),
        );
        if (response.statusCode == 200) {
          successCount++;
        }
      }
      
      debugPrint('✅ Advisory request sent to $successCount SMEs via Supabase Edge Functions');
    } catch (e) {
      debugPrint('❌ Error sending advisory request: $e');
    }
  }
  /// Send notification when SME accepts advisory request
  static Future<void> sendAdvisoryAcceptedNotification({
    required String raeUid,
    required String smeName,
    required String conversationId,
  }) async {
    try {
      // Get RAE's FCM token
      final profile = await Supabase.instance.client
          .from('profiles')
          .select('fcm_token')
          .eq('uid', raeUid)
          .maybeSingle();
      
      final fcmToken = profile?['fcm_token'] as String?;
      if (fcmToken == null || fcmToken.isEmpty) {
        debugPrint('⚠️ No FCM token found for RAE: $raeUid');
        return;
      }
      
      // Call Supabase Edge Function
      final response = await http.post(
        Uri.parse('$_supabaseUrl/functions/v1/send-fcm-notification'),
        headers: {
          'Authorization': 'Bearer ${Supabase.instance.client.auth.currentSession?.accessToken}',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'fcmToken': fcmToken,
          'title': 'Advisory Request Accepted! ✅',
          'body': '$smeName has accepted your request and is ready to help.',
          'data': {
            'type': 'advisory_accepted',
            'conversation_id': conversationId,
            'sme_name': smeName,
          },
        }),
      );
      
      if (response.statusCode == 200) {
        debugPrint('✅ Advisory accepted notification sent to RAE via Supabase Edge Function');
      } else {
        debugPrint('❌ Error sending advisory accepted notification: ${response.body}');
      }
    } catch (e) {
      debugPrint('❌ Error sending advisory accepted notification: $e');
    }
  }

  /// Send onboarding email to newly pre-registered user roles.
  static Future<void> sendRoleOnboardingEmail({
    required String recipientEmail,
    required String recipientName,
    required String onboardedByName,
    required String district,
    required String onboardedRole,
  }) async {
    try {
      final callable = _functions.httpsCallable('sendRaeOnboardingSms');
      await callable.call({
        'raeEmail': recipientEmail,
        'raeName': recipientName,
        'smeName': onboardedByName,
        'district': district,
        'onboardedRole': onboardedRole,
      });

      debugPrint('✅ Onboarding email sent for role: $onboardedRole');
    } catch (e) {
      debugPrint('❌ Error sending onboarding email: $e');
    }
  }

  /// Send onboarding email to newly pre-registered RAE.
  static Future<void> sendRaeOnboardingEmail({
    required String raeEmail,
    required String raeName,
    required String smeName,
    required String district,
  }) async {
    await sendRoleOnboardingEmail(
      recipientEmail: raeEmail,
      recipientName: raeName,
      onboardedByName: smeName,
      district: district,
      onboardedRole: 'RAE',
    );
  }
}