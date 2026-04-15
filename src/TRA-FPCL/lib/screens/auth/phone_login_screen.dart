import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:tra_fpcl_app/services/auth_service.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/services/language_service.dart';
import 'otp_verification_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const _greenLight = Color(0xFFE8F5E9);
  static const _greenButton = Color(0xFF43A047);

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final AuthService _authService = AuthService();

  String _selectedRole = 'RAE';
  bool _isLoading = false;

  // Display label → internal role code
  Map<String, String> _roleMap(AppLocalizations loc) => {
    loc.t('roleRAE'): 'RAE',
    loc.t('roleSME'): 'SME',
    loc.t('roleAdmin'): 'ADMIN',
    loc.t('roleSupplier'): 'SUPPLIER',
    loc.t('roleDeliveryPartner'): 'DELIVERY_PARTNER',
  };

  static Color _roleColor(String roleCode) {
    if (roleCode == 'RAE') return const Color(0xFF2E7D32);
    if (roleCode == 'ADMIN') return const Color(0xFF1D4ED8);
    if (roleCode == 'DELIVERY_PARTNER') return const Color(0xFFE65100);
    return const Color(0xFF6A1B9A);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendOTP() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);

    try {
      String phoneNumber = _phoneController.text.trim();
      if (!phoneNumber.startsWith('+')) phoneNumber = '+91$phoneNumber';
      _authService.setRole(_selectedRole);
      await _authService.sendOTP(phoneNumber);
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OTPVerificationScreen(
              phoneNumber: phoneNumber,
              selectedRole: _selectedRole,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: TextLocalized(e.toString()),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final languageService = context.watch<LanguageService>();
    final roleMap = _roleMap(loc);

    return Scaffold(
      backgroundColor: _greenLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFDFE6DD)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: languageService.locale.languageCode,
                      onChanged: (code) {
                        if (code != null) {
                          languageService.setLanguage(code);
                        }
                      },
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
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // App Logo
              Container(
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: ClipOval(
                  child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 18),
              TextLocalized(
                loc.t('welcomeBack'),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
              const SizedBox(height: 4),
              TextLocalized(
                loc.t('loginToContinue'),
                style: TextStyle(fontSize: 14, color: Color(0xFF43A047)),
              ),
              const SizedBox(height: 28),

              // White card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Role label
                      TextLocalized(
                        loc.t('selectYourRole'),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Role list
                      ...roleMap.entries.map((entry) {
                        final label = entry.key;
                        final code = entry.value;
                        final selected = _selectedRole == code;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedRole = code),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: selected
                                    ? _roleColor(code)
                                    : const Color(0xFFE0E0E0),
                              ),
                              borderRadius: BorderRadius.circular(10),
                              color: selected
                                  ? _roleColor(code).withValues(alpha: 0.04)
                                  : Colors.white,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selected
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  size: 18,
                                  color: selected
                                      ? _roleColor(code)
                                      : Colors.grey,
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: TextLocalized(
                                    label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: _roleColor(code),
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),

                      const SizedBox(height: 14),
                      TextLocalized(
                        loc.t('mobileNumber'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        decoration: InputDecoration(
                          hintText: loc.t('enter10DigitMobile'),
                          hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                          filled: true,
                          fillColor: const Color(0xFFF5F5F5),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return loc.t('pleaseEnterMobile');
                          }
                          if (value.length != 10) {
                            return loc.t('mobileMustBe10Digits');
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),

                      // Send OTP button
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _sendOTP,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _greenButton,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    TextLocalized(
                                      loc.t('sendOtp'),
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    SizedBox(width: 6),
                                    Icon(Icons.arrow_forward, size: 18),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextLocalized(
                          loc.t('otpInfo'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
