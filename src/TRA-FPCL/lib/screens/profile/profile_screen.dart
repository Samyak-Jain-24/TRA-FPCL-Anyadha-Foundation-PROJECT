import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../l10n/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../services/language_service.dart';
import '../../services/offline_sync_service.dart';
import '../../main.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// Universal Profile Screen — works for RAE, SME, SUPPLIER,
/// DELIVERY_PARTNER, and ADMIN.
///
/// - Loads profile from local SQLite cache first; falls back to Supabase.
/// - Allows editing name, email, and district.
/// - Shows role badge, last sync time, and an offline sync trigger.
/// - Accent colour adapts per role.
class ProfileScreen extends StatefulWidget {
  /// Set to false to hide the offline-sync card (e.g. on the web admin portal).
  final bool showSync;
  final bool requireCompletion;
  final VoidCallback? onCompleted;
  const ProfileScreen({
    super.key,
    this.showSync = true,
    this.requireCompletion = false,
    this.onCompleted,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _auth = AuthService();
  final _sync = OfflineSyncService();
  final _supabase = Supabase.instance.client;
  final _fbUser = firebase_auth.FirebaseAuth.instance.currentUser;

  // Form
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _villageCtrl = TextEditingController();
  final _mandalCtrl = TextEditingController();

  // State
  Map<String, dynamic>? _profile;
  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  bool _isOnline = true;
  DateTime? _lastSync;
  String? _errorKey;

  // Role → accent colour
  static Color _accentFor(String? role) {
    switch (role) {
      case 'SME':
        return const Color(0xFF7B2FDC);
      case 'SUPPLIER':
        return const Color(0xFF4F46E5);
      case 'ADMIN':
        return const Color(0xFF2563EB);
      default: // RAE
        return const Color(0xFF2E9B33);
    }
  }

  static String _roleLabel(String? role, AppLocalizations loc) {
    switch (role) {
      case 'SME':
        return loc.t('roleSME');
      case 'SUPPLIER':
        return loc.t('roleSupplier');
      case 'DELIVERY_PARTNER':
        return loc.t('roleDeliveryPartner');
      case 'ADMIN':
        return loc.t('roleAdmin');
      default:
        return loc.t('roleRAE');
    }
  }

  @override
  void initState() {
    super.initState();
    _editing = widget.requireCompletion;
    _loadProfile();
  }

  bool _isMandatoryRole(String? role) {
    return role == 'RAE';
  }

  bool _isExtendedEditableRole(String? role) {
    return role == 'ADMIN' || role == 'DELIVERY_PARTNER';
  }

  bool _isRequiredProfileComplete(Map<String, dynamic>? profile) {
    final role = profile?['role']?.toString();
    if (!_isMandatoryRole(role)) return true;

    final district = _districtCtrl.text.trim().isNotEmpty
        ? _districtCtrl.text.trim()
        : (profile?['district']?.toString().trim() ?? '');

    return district.isNotEmpty;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _districtCtrl.dispose();
    _villageCtrl.dispose();
    _mandalCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _errorKey = null;
    });

    final uid = _fbUser?.uid;
    if (uid == null) {
      setState(() {
        _loading = false;
        _errorKey = 'notSignedIn';
      });
      return;
    }

    // Check connectivity
    _isOnline = await _sync.isOnline();
    _lastSync = await _sync.lastSyncTime();

    Map<String, dynamic>? profile;

    // 1. Try local cache first (works offline)
    profile = await _sync.getLocalProfile(uid);

    // 2. If online and no local copy (or always refresh on open), fetch from Supabase
    if (_isOnline) {
      try {
        final remote = await _supabase
            .from('profiles')
            .select()
            .eq('uid', uid)
            .maybeSingle()
            .timeout(const Duration(seconds: 5));
        if (remote != null) {
          profile = remote;
          // Update local cache
          await _sync.syncProfile(uid);
          _lastSync = await _sync.lastSyncTime();
        }
      } catch (_) {
        // Use whatever local data we have
      }
    }

    if (profile == null) {
      setState(() {
        _loading = false;
        _errorKey = 'couldNotLoadProfile';
      });
      return;
    }

    _nameCtrl.text = profile['name']?.toString() ?? '';
    _emailCtrl.text = profile['email']?.toString() ?? '';
    _districtCtrl.text = profile['district']?.toString() ?? '';
    _villageCtrl.text = profile['village']?.toString() ?? '';
    _mandalCtrl.text = profile['mandal']?.toString() ?? '';

    if (mounted) {
      setState(() {
        _profile = profile;
        if (widget.requireCompletion && !_isRequiredProfileComplete(profile)) {
          _editing = true;
        }
        _loading = false;
      });
    }
  }

  Future<void> _saveProfile() async {
    final loc = AppLocalizations.of(context);

    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      await _auth.updateProfile(
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
      );

      // Also update district (not in AuthService.updateProfile — do it here)
      final uid = _fbUser?.uid;
      if (uid != null) {
        final role = _profile?['role']?.toString();
        final profileUpdates = <String, dynamic>{
          'district': _districtCtrl.text.trim(),
          'updated_at': DateTime.now().toIso8601String(),
        };

        if (_isExtendedEditableRole(role)) {
          profileUpdates['village'] = _villageCtrl.text.trim();
          profileUpdates['mandal'] = _mandalCtrl.text.trim();
        }

        try {
          await _supabase.from('profiles').update(profileUpdates).eq('uid', uid);
        } catch (schemaError) {
          final msg = schemaError.toString();
          final fallbackUpdates = Map<String, dynamic>.from(profileUpdates);

          if (msg.contains("'village'")) {
            fallbackUpdates.remove('village');
          }
          if (msg.contains("'mandal'")) {
            fallbackUpdates.remove('mandal');
          }

          if (fallbackUpdates.length == profileUpdates.length) {
            rethrow;
          }

          await _supabase
              .from('profiles')
              .update(fallbackUpdates)
              .eq('uid', uid);
        }

        // Refresh local cache
        await _sync.syncProfile(uid);
      }

      if (mounted) {
        final role = _profile?['role']?.toString();
        final completedNow = !_isMandatoryRole(role) ||
            _districtCtrl.text.trim().isNotEmpty;
        setState(() {
          _profile = {
            ..._profile!,
            'name': _nameCtrl.text.trim(),
            'email': _emailCtrl.text.trim(),
            'district': _districtCtrl.text.trim(),
            if (_isExtendedEditableRole(role))
              'village': _villageCtrl.text.trim(),
            if (_isExtendedEditableRole(role))
              'mandal': _mandalCtrl.text.trim(),
          };
          _editing = false;
          _saving = false;
        });

        if (widget.requireCompletion && completedNow) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            widget.onCompleted?.call();
          });
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized(loc.t('profileUpdated')),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _triggerSync() async {
    final loc = AppLocalizations.of(context);

    final uid = _fbUser?.uid;
    if (uid == null) return;
    if (!(await _sync.isOnline())) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: TextLocalized(loc.t('noInternetSyncUnavailable'))),
      );
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: TextLocalized(loc.t('syncingData'))),
    );
    await _sync.syncAll(uid);
    final last = await _sync.lastSyncTime();
    if (mounted) {
      setState(() => _lastSync = last);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: TextLocalized(loc.t('syncComplete')),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final languageService = context.watch<LanguageService>();
    final role = _profile?['role']?.toString();
    final accent = _accentFor(role);

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Column(
          children: [
            // -- Top bar ----------------------------------------------
            Container(
              color: accent,
              padding: const EdgeInsets.fromLTRB(4, 8, 16, 16),
              child: Row(
                children: [
                  if (!widget.requireCompletion)
                    IconButton(
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                      onPressed: () => Navigator.pop(context),
                    )
                  else
                    const SizedBox(width: 48),
                  Expanded(
                    child: TextLocalized(
                      loc.t('myProfile'),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (!_loading && _profile != null)
                    TextButton.icon(
                      onPressed: _editing
                          ? (_saving ? null : _saveProfile)
                          : () => setState(() => _editing = true),
                      icon: Icon(
                        _editing ? Icons.check : Icons.edit,
                        color: Colors.white,
                        size: 18,
                      ),
                      label: TextLocalized(
                        _editing
                            ? (_saving ? loc.t('saving') : loc.t('save'))
                            : loc.t('edit'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  if (_editing && !widget.requireCompletion)
                    TextButton(
                      onPressed: () {
                        // Revert to saved values
                        _nameCtrl.text = _profile?['name']?.toString() ?? '';
                        _emailCtrl.text = _profile?['email']?.toString() ?? '';
                        _districtCtrl.text =
                            _profile?['district']?.toString() ?? '';
                        _villageCtrl.text =
                          _profile?['village']?.toString() ?? '';
                        _mandalCtrl.text =
                          _profile?['mandal']?.toString() ?? '';
                        setState(() => _editing = false);
                      },
                      child: TextLocalized(loc.t('cancel'),
                          style: TextStyle(color: Colors.white70)),
                    ),
                ],
              ),
            ),

            // -- Body -------------------------------------------------
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorKey != null
                      ? _buildError(loc)
                      : _buildContent(accent, loc, languageService),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(AppLocalizations loc) {
    final errorText = _errorKey == 'notSignedIn'
        ? loc.t('notSignedIn')
        : loc.t('couldNotLoadProfile');

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            TextLocalized(
              errorText,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadProfile,
              child: TextLocalized(loc.t('retry')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    Color accent,
    AppLocalizations loc,
    LanguageService languageService,
  ) {
    final role = _profile?['role']?.toString();
    final phone = _fbUser?.phoneNumber ?? _profile?['phone']?.toString() ?? '—';
    final initials = _nameCtrl.text.isNotEmpty
        ? _nameCtrl.text.trim().split(' ').map((w) => w[0]).take(2).join().toUpperCase()
        : (phone.length >= 2 ? phone.substring(phone.length - 2) : '?');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            // -- Avatar + role badge ----------------------------------
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: accent.withValues(alpha: 0.15),
                    child: TextLocalized(
                      initials,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextLocalized(
                    _nameCtrl.text.isNotEmpty
                        ? _nameCtrl.text
                        : loc.t('noNameSet'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 5),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accent.withValues(alpha: 0.3)),
                    ),
                    child: TextLocalized(
                      _roleLabel(role, loc),
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            _infoCard(
              title: loc.t('language'),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: languageService.locale.languageCode,
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                      filled: true,
                      fillColor: const Color(0xFFF5F5F5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'en',
                        child: Text(loc.t('english')),
                      ),
                      DropdownMenuItem(
                        value: 'te',
                        child: Text(loc.t('telugu')),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        languageService.setLanguage(value);
                      }
                    },
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // -- Fixed info (phone — read-only) -----------------------
            _infoCard(
              title: loc.t('account'),
              children: [
                _readOnlyRow(Icons.phone, loc.t('phone'), phone),
                _readOnlyRow(Icons.badge_outlined, loc.t('role'), role ?? '—'),
              ],
            ),

            const SizedBox(height: 12),

            // -- Editable fields --------------------------------------
            _infoCard(
              title: loc.t('personalDetails'),
              children: [
                _editableRow(
                  icon: Icons.person_outline,
                  label: loc.t('fullName'),
                  controller: _nameCtrl,
                  enabled: _editing,
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? loc.t('nameRequired') : null,
                ),
                const Divider(height: 1),
                _editableRow(
                  icon: Icons.email_outlined,
                  label: loc.t('email'),
                  controller: _emailCtrl,
                  enabled: _editing,
                  keyboardType: TextInputType.emailAddress,
                ),
                const Divider(height: 1),
                _editableRow(
                  icon: Icons.location_on_outlined,
                  label: loc.t('district'),
                  controller: _districtCtrl,
                  enabled: _editing,
                  validator: (v) {
                    if (_isMandatoryRole(role) &&
                        (v == null || v.trim().isEmpty)) {
                      return 'District is required';
                    }
                    return null;
                  },
                ),
                if (_isExtendedEditableRole(role)) const Divider(height: 1),
                if (_isExtendedEditableRole(role))
                  _editableRow(
                    icon: Icons.cottage_outlined,
                    label: 'Village',
                    controller: _villageCtrl,
                    enabled: _editing,
                  ),
                if (_isExtendedEditableRole(role)) const Divider(height: 1),
                if (_isExtendedEditableRole(role))
                  _editableRow(
                    icon: Icons.map_outlined,
                    label: 'Mandal',
                    controller: _mandalCtrl,
                    enabled: _editing,
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // -- Offline sync card (mobile only) ----------------------
            if (widget.showSync) _buildSyncCard(accent, loc),

            const SizedBox(height: 20),

            // -- Sign out button --------------------------------------
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: TextLocalized(loc.t('signOutConfirmTitle')),
                      content: TextLocalized(loc.t('signOutConfirmMessage')),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: TextLocalized(loc.t('cancel')),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: TextLocalized(
                            loc.t('signOut'),
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true && mounted) {
                    await AuthService().signOut();
                    // Use pushAndRemoveUntil instead of popUntil false
                    // to avoid popping the root app frame and showing a black screen on modern Android.
                    if (mounted) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const AuthWrapper()),
                        (_) => false,
                      );
                    }
                  }
                },
                icon: const Icon(Icons.logout, color: Colors.red),
                label: TextLocalized(loc.t('signOut'),
                  style: const TextStyle(color: Colors.red, fontSize: 15)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSyncCard(Color accent, AppLocalizations loc) {
    final lastSyncStr = _lastSync == null
        ? loc.t('neverSynced')
        : loc.tp('lastSyncedAt', {'time': _formatSyncTime(_lastSync!, loc)});

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.sync, color: accent, size: 20),
              const SizedBox(width: 8),
              TextLocalized(
                loc.t('offlineDataSync'),
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _isOnline
                      ? Colors.green.withValues(alpha: 0.1)
                      : Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TextLocalized(
                  _isOnline ? loc.t('online') : loc.t('offline'),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _isOnline ? Colors.green[700] : Colors.orange[700],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextLocalized(
            lastSyncStr,
            style: const TextStyle(fontSize: 12, color: Color(0xFF9E9E9E)),
          ),
          const SizedBox(height: 4),
          TextLocalized(
            loc.t('syncDescription'),
            style: const TextStyle(fontSize: 12, color: Color(0xFF757575)),
          ),
          if (!OfflineSyncService().supported)
            Padding(
              padding: EdgeInsets.only(top: 6),
              child: TextLocalized(
                loc.t('offlineSyncNotAvailableOnWeb'),
                style: const TextStyle(fontSize: 12, color: Colors.orange),
              ),
            )
          else ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 38,
              child: ElevatedButton.icon(
                onPressed: _isOnline ? _triggerSync : null,
                icon: const Icon(Icons.cloud_download_outlined, size: 16),
                label: TextLocalized(loc.t('syncNow')),
                style: ElevatedButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // -- Reusable row widgets --------------------------------------------------

  Widget _infoCard({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextLocalized(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF9E9E9E),
                letterSpacing: 0.5,
              ),
            ),
          ),
          ...children,
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _readOnlyRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: const Color(0xFF9E9E9E)),
          const SizedBox(width: 12),
          SizedBox(
            width: 90,
            child: TextLocalized(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF757575),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: TextLocalized(
              value,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _editableRow({
    required IconData icon,
    required String label,
    required TextEditingController controller,
    required bool enabled,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 20, color: const Color(0xFF9E9E9E)),
          const SizedBox(width: 12),
          SizedBox(
            width: 90,
            child: TextLocalized(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF757575),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: enabled
                ? TextFormField(
                    controller: controller,
                    keyboardType: keyboardType,
                    validator: validator,
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      filled: true,
                      fillColor: const Color(0xFFF5F5F5),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  )
                : ValueListenableBuilder<TextEditingValue>(
                    valueListenable: controller,
                  builder: (context, val, value) => TextLocalized(
                      val.text.isNotEmpty ? val.text : '—',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  String _formatSyncTime(DateTime dt, AppLocalizations loc) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return loc.t('justNow');
    if (diff.inMinutes < 60) {
      return loc.tp('minutesAgo', {'minutes': '${diff.inMinutes}'});
    }
    if (diff.inHours < 24) {
      return loc.tp('hoursAgo', {'hours': '${diff.inHours}'});
    }
    return loc.tp('daysAgo', {'days': '${diff.inDays}'});
  }
}
