import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'notification_service.dart';

class AuthService {
  // Singleton pattern
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();
  final firebase_auth.FirebaseAuth _firebaseAuth =
      firebase_auth.FirebaseAuth.instance;
  final SupabaseClient _supabase = Supabase.instance.client;

  /// Current Firebase user
  firebase_auth.User? get currentUser => _firebaseAuth.currentUser;

  /// Current Supabase user
  User? get currentSupabaseUser => _supabase.auth.currentUser;

  /// Verification ID for phone auth
  String? _verificationId;

  /// Selected role — set BEFORE sendOTP so verificationCompleted can use it
  String? _selectedRole;

  /// SharedPreferences key for persisting role across app restarts
  static const _roleKey = 'user_role';
  static const _forceRaeProfileCompletionPrefix =
      'force_rae_profile_completion_';
  static const _raeNotOnboardedMessage =
      'RAE login is only for onboarded users. Ask SME/Admin to onboard this phone number first.';
  static const _configuredAdminPhones =
      String.fromEnvironment('FPCL_ADMIN_PHONES');
  static const _legacyConfiguredAdminPhone =
      String.fromEnvironment('FPCL_ADMIN_PHONE');
  static const _testingBypassPhones =
      String.fromEnvironment('FPCL_TEST_BYPASS_PHONES');
  static const _rolesRequiringPreOnboarding = {
    'RAE',
    'SME',
    'SUPPLIER',
    'DELIVERY_PARTNER',
    'ADMIN',
  };

  // -----------------------------------------------------------------------
  // Role helpers
  // -----------------------------------------------------------------------

  /// Call this in PhoneLoginScreen BEFORE sendOTP so the auto-verification
  /// callback (verificationCompleted) already has the correct role.
  void setRole(String role) {
    _selectedRole = role;
    debugPrint('🏷️ Role pre-set to: $role');
  }

  /// Persist role to device storage.
  Future<void> cacheRole(String role) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_roleKey, role);
    debugPrint('💾 Role cached locally: $role');
  }

  /// Read the locally cached role. Returns null if never set.
  Future<String?> getCachedRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_roleKey);
  }

  /// Clear cached role on sign-out.
  Future<void> clearCachedRole() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_roleKey);
    debugPrint('🗑️ Cached role cleared');
  }

  Future<void> markForceRaeProfileCompletion(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_forceRaeProfileCompletionPrefix$uid', true);
  }

  Future<bool> shouldForceRaeProfileCompletion(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_forceRaeProfileCompletionPrefix$uid') ?? false;
  }

  Future<void> clearForceRaeProfileCompletion(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_forceRaeProfileCompletionPrefix$uid');
  }

  String _normalizePhone(String phone) {
    final trimmed = phone.trim();
    if (trimmed.isEmpty) return '';

    final hasPlusPrefix = trimmed.startsWith('+');
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');
    if (digitsOnly.isEmpty) return '';

    if (hasPlusPrefix) {
      return '+$digitsOnly';
    }

    if (digitsOnly.length == 10) {
      return '+91$digitsOnly';
    }

    if (digitsOnly.length == 12 && digitsOnly.startsWith('91')) {
      return '+$digitsOnly';
    }

    return '+$digitsOnly';
  }

  List<String> _phoneVariants(String phone) {
    final trimmed = phone.trim();
    final normalized = _normalizePhone(trimmed);
    final digitsOnly = trimmed.replaceAll(RegExp(r'\D'), '');

    final variants = <String>{
      if (trimmed.isNotEmpty) trimmed,
      if (normalized.isNotEmpty) normalized,
      if (digitsOnly.isNotEmpty) digitsOnly,
      if (digitsOnly.length == 12 && digitsOnly.startsWith('91'))
        digitsOnly.substring(2),
      if (digitsOnly.length == 10) '+91$digitsOnly',
    };

    return variants.toList();
  }

  Future<Map<String, dynamic>?> _findProfileByPhone({
    required String phone,
    String? role,
  }) async {
    final variants = _phoneVariants(phone);
    for (final variant in variants) {
      final row = role == null
          ? await _supabase
                .from('profiles')
                .select()
                .eq('phone', variant)
                .maybeSingle()
          : await _supabase
                .from('profiles')
                .select()
                .eq('phone', variant)
                .eq('role', role)
                .maybeSingle();

      if (row != null) {
        return Map<String, dynamic>.from(row as Map);
      }
    }
    return null;
  }

  bool _isTestingBypassPhone(String normalizedPhone) {
    if (!kDebugMode) return false;

    final rawList = _testingBypassPhones.trim();
    if (rawList.isEmpty) return false;

    final configuredPhones = <String>{};
    for (final entry in rawList.split(',')) {
      final normalized = _normalizePhone(entry);
      if (normalized.isNotEmpty) {
        configuredPhones.add(normalized);
      }
    }

    return configuredPhones.contains(normalizedPhone);
  }

  void _assertAdminPhonePolicy(String normalizedPhone) {
    final configuredAdminPhones = <String>{};

    final rawList = _configuredAdminPhones.trim();
    if (rawList.isNotEmpty) {
      final entries = rawList.split(',');
      for (final entry in entries) {
        final normalized = _normalizePhone(entry);
        if (normalized.isNotEmpty) {
          configuredAdminPhones.add(normalized);
        }
      }
    }

    // Backward compatibility for older single-value config.
    final legacyPhone = _normalizePhone(_legacyConfiguredAdminPhone);
    if (legacyPhone.isNotEmpty) {
      configuredAdminPhones.add(legacyPhone);
    }

    // Allowlist is optional. When not configured, ADMIN access is still
    // enforced by onboarding/profile role checks.
    if (configuredAdminPhones.isEmpty) {
      debugPrint(
        '⚠️ FPCL_ADMIN_PHONES is not configured; using onboarding-based ADMIN checks only.',
      );
      return;
    }

    if (!configuredAdminPhones.contains(normalizedPhone)) {
      throw Exception(
        'Only configured FPCL Admin phone numbers can request ADMIN login.',
      );
    }
  }

  Future<void> _assertOtpPolicyBeforeSend(String phoneNumber) async {
    final selectedRole = _selectedRole ?? 'RAE';
    final normalizedPhone = _normalizePhone(phoneNumber);

    if (normalizedPhone.isEmpty) {
      throw Exception('Invalid phone number. Use format: +91XXXXXXXXXX');
    }

    if (_isTestingBypassPhone(normalizedPhone)) {
      debugPrint('🧪 Test bypass enabled for phone: $normalizedPhone');
      return;
    }

    if (!_rolesRequiringPreOnboarding.contains(selectedRole)) {
      return;
    }

    if (selectedRole == 'ADMIN') {
      _assertAdminPhonePolicy(normalizedPhone);
    }

    final onboarded = await _findProfileByPhone(
      phone: normalizedPhone,
      role: selectedRole,
    );

    if (onboarded == null) {
      if (selectedRole == 'RAE') {
        throw Exception(
          'RAE login is only for onboarded users. Ask SME/Admin to onboard this phone number first.',
        );
      }

      if (selectedRole == 'ADMIN') {
        throw Exception(
          'This phone number is not onboarded as ADMIN. Contact system administrator.',
        );
      }

      throw Exception(
        'This role must be onboarded by FPCL Admin before login. Contact Admin to pre-register your phone number.',
      );
    }
  }

  /// Send OTP to phone number.
  /// Uses a Completer so this method only returns AFTER codeSent fires,
  /// ensuring _verificationId is always set before the OTP screen is shown.
  Future<bool> sendOTP(String phoneNumber) async {
    await _assertOtpPolicyBeforeSend(phoneNumber);

    debugPrint('📱 Sending OTP to: $phoneNumber');
    debugPrint('ℹ️ Only Firebase test numbers work without billing enabled.');

    final completer = Completer<bool>();

    await _firebaseAuth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted:
          (firebase_auth.PhoneAuthCredential credential) async {
            // Auto-verification (Android only) — sign in immediately.
            debugPrint('✅ Auto verification completed');
            try {
              await _signInWithCredential(credential);
            } catch (e) {
              debugPrint('❌ Auto sign-in failed: $e');
            }
            if (!completer.isCompleted) completer.complete(true);
          },
      verificationFailed: (firebase_auth.FirebaseAuthException e) {
        debugPrint('❌ Verification failed: ${e.code} - ${e.message}');
        if (completer.isCompleted) return;
        if (e.code == 'invalid-phone-number') {
          completer.completeError(
            Exception('Invalid phone number. Use format: +91XXXXXXXXXX'),
          );
        } else if (e.message?.contains('BILLING_NOT_ENABLED') == true) {
          completer.completeError(
            Exception(
              'Real phone numbers require Firebase billing (Blaze plan). '
              'Please use a Firebase test number instead.',
            ),
          );
        } else {
          completer.completeError(
            Exception('Verification failed: ${e.message}'),
          );
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        debugPrint(
          '✅ OTP sent! Verification ID: ${verificationId.substring(0, 10)}...',
        );
        _verificationId = verificationId;
        if (!completer.isCompleted) completer.complete(true);
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        debugPrint('⏱️ Auto-retrieval timeout');
        _verificationId = verificationId;
      },
      timeout: const Duration(seconds: 60),
    );

    // Wait for codeSent or verificationFailed before returning.
    return completer.future;
  }

  /// Verify OTP and sign in with selected role
  /// Returns true if sign-in was successful
  Future<bool> verifyOTPWithRole(String otp, String role) async {
    try {
      debugPrint('🔐 Verifying OTP: $otp for role: $role');

      if (_verificationId == null) {
        debugPrint('❌ No verification ID found');
        throw Exception('Verification ID not found. Please request OTP first.');
      }

      debugPrint(
        '✓ Verification ID exists: ${_verificationId!.substring(0, 10)}...',
      );

      // Store the role for profile creation
      _selectedRole = role;

      final credential = firebase_auth.PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: otp,
      );

      debugPrint('📝 Credential created, attempting sign in...');
      await _signInWithCredential(credential);
      debugPrint('✅ Sign in successful!');
      return true;
    } on firebase_auth.FirebaseAuthException catch (e) {
      debugPrint('❌ Firebase Auth error: ${e.code} - ${e.message}');
      if (e.code == 'invalid-verification-code') {
        throw Exception(
          'Invalid OTP code. Please check:\n'
          '1. For test numbers: Enter the exact code from Firebase Console\n'
          '2. For real numbers: Check the SMS you received',
        );
      } else if (e.code == 'session-expired') {
        throw Exception('OTP session expired. Please request a new OTP.');
      }
      throw Exception('Verification failed: ${e.message}');
    } catch (e) {
      debugPrint('❌ OTP verification error: $e');
      if (e.toString().contains(_raeNotOnboardedMessage)) {
        throw Exception(_raeNotOnboardedMessage);
      }
      throw Exception('Failed to verify OTP: $e');
    }
  }

  /// Verify OTP and sign in
  /// Returns true if sign-in was successful
  Future<bool> verifyOTP(String otp) async {
    return verifyOTPWithRole(otp, 'RAE'); // Default role
  }

  /// Sign in with phone credential
  Future<void> _signInWithCredential(
    firebase_auth.PhoneAuthCredential credential,
  ) async {
    try {
      debugPrint('🔄 Signing in with credential...');

      // Pre-cache the selected role BEFORE Firebase sign-in so that when
      // authStateChanges() fires and DashboardRouter rebuilds, it immediately
      // reads the correct role from cache (avoiding a stale-Supabase race).
      if (_selectedRole != null) {
        await cacheRole(_selectedRole!);
      }

      // Sign in with Firebase
      final userCredential = await _firebaseAuth.signInWithCredential(
        credential,
      );
      final user = userCredential.user;

      debugPrint('👤 Firebase user: ${user?.uid}');

      if (user == null) {
        debugPrint('❌ User is null after sign-in');
        throw Exception('User is null after sign-in');
      }

      // Check and create profile in Supabase
      await _ensureProfileExists(user.uid, user.phoneNumber);

      // After successful sign-in, refresh and save the FCM token.
      // This is the right place because the user's UID is now available.
      // NotificationService.initialize() runs at app start before auth, so
      // the token cannot be saved to the correct profile at that point.
      try {
        await NotificationService().refreshAndSaveToken();
      } catch (e) {
        debugPrint('⚠️ Could not save FCM token after sign-in: $e');
      }
    } catch (e) {
      try {
        await _firebaseAuth.signOut();
        await clearCachedRole();
      } catch (_) {}
      if (e.toString().contains(_raeNotOnboardedMessage)) {
        rethrow;
      }
      throw Exception('Sign-in failed: $e');
    }
  }

  /// Ensures profile exists and enforces strict onboarding policy.
  /// Role selection at login does not grant access unless onboarding rules pass.
  Future<void> _ensureProfileExists(String uid, String? phoneNumber) async {
    final selectedRole = _selectedRole ?? 'RAE';
    final normalizedPhone = _normalizePhone(phoneNumber ?? '');
    final now = DateTime.now().toIso8601String();
    String roleToPersist = selectedRole;
    bool shouldForceRaeCompletion = false;
    final isTestBypassPhone = _isTestingBypassPhone(normalizedPhone);
    String? legacyUidToMigrate;

    if (selectedRole == 'ADMIN' && !isTestBypassPhone) {
      _assertAdminPhonePolicy(normalizedPhone);
    }

    try {
      debugPrint('📊 Checking profile for UID: $uid');

      final response = await _supabase
          .from('profiles')
          .select()
          .eq('uid', uid)
          .maybeSingle();
      Map<String, dynamic>? preRegistered;

      if (response == null) {
        // ── Check for pre-registered profile (onboarded by SME/Admin) ───
        // Match by phone number to link the pre-registered profile
        if (normalizedPhone.isNotEmpty) {
          preRegistered = await _findProfileByPhone(
            phone: normalizedPhone,
            role: selectedRole,
          );
        }

        if (preRegistered != null) {
          final preRegisteredRole = preRegistered['role']?.toString().trim();
          roleToPersist =
              (preRegisteredRole != null && preRegisteredRole.isNotEmpty)
              ? preRegisteredRole
              : selectedRole;

          if (roleToPersist == 'RAE') {
            shouldForceRaeCompletion = true;
          }

          // Found a pre-registered profile — update its uid to the Firebase uid
          final oldUid = preRegistered['uid']?.toString() ?? '';
          if (oldUid.isNotEmpty && oldUid != uid) {
            legacyUidToMigrate = oldUid;
            debugPrint(
              '🔗 Found pre-registered profile ($oldUid). Linking to Firebase UID: $uid',
            );
            try {
              if (roleToPersist == 'DELIVERY_PARTNER') {
                // Migrate dependent references first so UID swap doesn't fail
                // due to foreign key constraints.
                await _supabase
                    .from('orders')
                    .update({
                      'delivery_partner_uid': uid,
                      'updated_at': now,
                    })
                    .eq('delivery_partner_uid', oldUid);

                try {
                  await _supabase
                      .from('delivery_tracking_sessions')
                      .update({'delivery_partner_id': uid})
                      .eq('delivery_partner_id', oldUid);
                } catch (_) {
                  // Table may not exist in older environments.
                }
              }

              await _supabase
                  .from('profiles')
                  .update({
                    'uid': uid,
                    'phone': normalizedPhone,
                    'role': roleToPersist,
                    'updated_at': now,
                  })
                  .eq('uid', oldUid);
              debugPrint(
                '✅ Pre-registered profile linked to Firebase UID: $uid',
              );
            } catch (linkErr) {
              // Fallback to UID upsert if linking by UID update fails.
              debugPrint(
                '⚠️ Pre-registered UID link failed, falling back to upsert: $linkErr',
              );
              await _supabase.from('profiles').upsert({
                'uid': uid,
                'name': preRegistered['name']?.toString() ?? '',
                'phone': normalizedPhone,
                'district': preRegistered['district']?.toString() ?? '',
                'email': preRegistered['email']?.toString() ?? '',
                'role': roleToPersist,
                'created_at': now,
                'updated_at': now,
              }, onConflict: 'uid');
            }
          }
        } else {
          if (isTestBypassPhone) {
            roleToPersist = selectedRole;
            if (roleToPersist == 'RAE') {
              shouldForceRaeCompletion = true;
            }
            debugPrint(
              '🧪 Creating test bypass profile with role: $selectedRole',
            );
            await _supabase.from('profiles').upsert({
              'uid': uid,
              'phone': normalizedPhone,
              'role': roleToPersist,
              'created_at': now,
              'updated_at': now,
            }, onConflict: 'uid');
          } else if (selectedRole == 'RAE') {
            throw Exception(_raeNotOnboardedMessage);
          } else if (selectedRole == 'ADMIN') {
            throw Exception(
              'This phone number is not onboarded as ADMIN. Contact system administrator.',
            );
          } else {
            throw Exception(
              'This role must be onboarded by FPCL Admin before login. Contact Admin to pre-register your phone number.',
            );
          }
        }
      } else {
        // ── Existing user: preserve stored role ────────────────────
        final storedRole = response['role']?.toString().trim();
        roleToPersist = (storedRole != null && storedRole.isNotEmpty)
            ? storedRole
            : selectedRole;
        debugPrint('ℹ️ Profile exists with role: $roleToPersist (preserved)');
      }

      // Final upsert guarantees profile row exists for this Firebase UID.
      await _supabase.from('profiles').upsert({
        'uid': uid,
        'phone': normalizedPhone,
        'role': roleToPersist,
        'created_at': now,
        'updated_at': now,
      }, onConflict: 'uid');

      // If DELIVERY_PARTNER had pre-registered UID, move legacy assignments
      // so dispatched orders become visible immediately after first login.
      if (roleToPersist == 'DELIVERY_PARTNER' &&
          legacyUidToMigrate != null &&
          legacyUidToMigrate != uid) {
        try {
          await _supabase
              .from('orders')
              .update({
                'delivery_partner_uid': uid,
                'updated_at': now,
              })
              .eq('delivery_partner_uid', legacyUidToMigrate!);

          try {
            await _supabase
                .from('delivery_tracking_sessions')
                .update({'delivery_partner_id': uid})
                .eq('delivery_partner_id', legacyUidToMigrate!);
          } catch (_) {
            // Table may not exist in older environments.
          }

          try {
            await _supabase
                .from('profiles')
                .delete()
                .eq('uid', legacyUidToMigrate!);
          } catch (_) {
            // Keep the fallback row if cleanup is blocked by constraints/policies.
          }
        } catch (migrationError) {
          debugPrint(
            '⚠️ Could not migrate delivery assignments from $legacyUidToMigrate to $uid: $migrationError',
          );
        }
      }

      final verify = await _supabase
          .from('profiles')
          .select('uid, role')
          .eq('uid', uid)
          .maybeSingle();
      if (verify == null) {
        throw Exception('Profile sync verification failed for UID: $uid');
      }

      // ── Always cache the role locally so routing survives Supabase failures
      await cacheRole(verify['role']?.toString() ?? roleToPersist);

      if (shouldForceRaeCompletion && roleToPersist == 'RAE') {
        await markForceRaeProfileCompletion(uid);
      }

      debugPrint('✅ Profile sync verified for UID: $uid');
    } on SocketException catch (e) {
      debugPrint('❌ Network error syncing profile: $e');
      rethrow;
    } catch (e) {
      debugPrint('❌ Error ensuring profile exists: $e');
      rethrow;
    } finally {
      // Always clear the in-memory role selection after use.
      _selectedRole = null;
    }
  }

  /// Get user profile from Supabase
  Future<Map<String, dynamic>?> getUserProfile() async {
    try {
      final user = currentUser;
      if (user == null) return null;

      final response = await _supabase
          .from('profiles')
          .select()
          .eq('uid', user.uid)
          .maybeSingle();

      return response;
    } catch (e) {
      throw Exception('Failed to get user profile: $e');
    }
  }

  /// Update user profile
  Future<void> updateProfile({
    String? name,
    String? email,
    String? role,
  }) async {
    try {
      final user = currentUser;
      if (user == null) throw Exception('No user signed in');

      final updates = <String, dynamic>{
        'updated_at': DateTime.now().toIso8601String(),
      };

      if (name != null) updates['name'] = name;
      if (email != null) updates['email'] = email;
      if (role != null) updates['role'] = role;

      await _supabase.from('profiles').update(updates).eq('uid', user.uid);
    } catch (e) {
      throw Exception('Failed to update profile: $e');
    }
  }

  /// Sign out from both Firebase and Supabase and clear local cache
  Future<void> signOut() async {
    try {
      // Best effort cleanup for shared devices.
      try {
        await NotificationService().clearToken();
      } catch (e) {
        debugPrint('⚠️ Could not clear FCM token on sign-out: $e');
      }
      await clearCachedRole();
      await _firebaseAuth.signOut();
      await _supabase.auth.signOut();
    } catch (e) {
      throw Exception('Failed to sign out: $e');
    }
  }

  /// Check if user is signed in
  bool isSignedIn() {
    return currentUser != null;
  }

  /// Stream of auth state changes
  Stream<firebase_auth.User?> authStateChanges() {
    return _firebaseAuth.authStateChanges();
  }
}
