import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'firebase_options.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'services/auth_service.dart';
import 'services/cart_service.dart';
import 'services/language_service.dart';
import 'services/offline_sync_service.dart';
import 'services/notification_service.dart';
import 'l10n/app_localizations.dart';
import 'screens/auth/phone_login_screen.dart';
import 'screens/dashboard/rae_dashboard.dart';
import 'screens/dashboard/sme_dashboard.dart';
import 'screens/dashboard/supplier_dashboard.dart';
import 'screens/dashboard/delivery_partner_dashboard.dart';
import 'screens/admin/admin_dashboard.dart';
import 'screens/profile/profile_screen.dart';
import 'package:tra_fpcl_app/widgets/text_localized.dart';

/// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  debugPrint('📨 Background message: ${message.notification?.title}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Initialize Supabase
  await Supabase.initialize(
    url: 'https://hwlwxzyrcaxjjlnnokxk.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh3bHd4enlyY2F4ampsbm5va3hrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzI3NjcxMDgsImV4cCI6MjA4ODM0MzEwOH0.RnR9KTt-tUVej8qSkOMCpiJy6AzvVzOiJrBZl2r43Fg',
  );

  // Initialize offline SQLite cache (mobile only — no-op on web)
  await OfflineSyncService().init();

  // Initialize FCM
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  await NotificationService().initialize();

  final initialLocale = await LanguageService.loadInitialLocale();
  runApp(MyApp(initialLocale: initialLocale));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.initialLocale = const Locale('en')});

  final Locale initialLocale;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CartService()),
        ChangeNotifierProvider(
          create: (_) => LanguageService(initialLocale: initialLocale),
        ),
      ],
      child: Consumer<LanguageService>(
        builder: (context, languageService, _) => MaterialApp(
          title: 'TRA FPCL',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
            useMaterial3: true,
          ),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          locale: languageService.locale,
          home: const AuthWrapper(),
        ),
      ),
    );
  }
}

/// AuthWrapper listens to Supabase auth state and routes accordingly
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final firebase_auth.FirebaseAuth _firebaseAuth =
      firebase_auth.FirebaseAuth.instance;
  firebase_auth.User? _currentUser;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeAuth();
  }

  /// Initialize auth state and set up listener
  void _initializeAuth() {
    // Get initial Firebase user
    final initialUser = _firebaseAuth.currentUser;
    setState(() {
      _currentUser = initialUser;
      _isLoading = false;
    });

    // If user is already signed in on app restart, refresh their FCM token
    // so notifications continue to work even if the token was never saved.
    if (initialUser != null) {
      NotificationService().refreshAndSaveToken().ignore();
    }

    // Listen to Firebase auth state changes (works offline!)
    _firebaseAuth.authStateChanges().listen((firebase_auth.User? user) {
      setState(() {
        _currentUser = user;
      });

      // Optional: Log auth events for debugging
      if (_currentUser != null) {
        debugPrint('Firebase user signed in: ${_currentUser!.uid}');
      } else {
        debugPrint('User signed out');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Show loading screen while checking auth state
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Route based on authentication state
    // Similar to React Router: user ? <Dashboard /> : <Login />
    return _currentUser != null
        ? const DashboardRouter()
        : const PhoneLoginScreen();
  }
}

/// Dashboard Router - Routes to role-specific dashboard
class DashboardRouter extends StatelessWidget {
  const DashboardRouter({super.key});

  static const _raeProfileGateSeenPrefix = 'rae_profile_gate_seen_';

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return FutureBuilder<Map<String, dynamic>?>(
      future: _getUserProfile(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final profile = snapshot.data;

        // If BOTH cache and Supabase failed, show a recovery screen instead of
        // silently routing to RAE (which was masking the real error before).
        if (profile == null) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    TextLocalized(
                      loc.t('couldNotLoadProfile'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextLocalized(
                      loc.t('checkConnectionTryAgain'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    ElevatedButton(
                      onPressed: () async {
                        await AuthService().signOut();
                      },
                      child: TextLocalized(loc.t('signOutRetry')),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final role = profile['role']?.toString() ?? 'RAE';
        final needsCompletion = profile['__forceRaeProfileCompletion'] == true;

        // Route to role-specific dashboard
        switch (role) {
          case 'RAE':
            if (needsCompletion) {
              return _MandatoryProfileCompletionGate(
                role: role,
                dashboard: const RAEDashboard(),
              );
            }
            return const RAEDashboard();
          case 'SME':
            return const SMEDashboard();
          case 'ADMIN':
            return const AdminDashboard();
          case 'SUPPLIER':
            return const SupplierDashboard();
          case 'DELIVERY_PARTNER':
            return const DeliveryPartnerDashboard();
          default:
            return const RAEDashboard();
        }
      },
    );
  }

  Future<Map<String, dynamic>?> _getUserProfile() async {
    final firebaseUser = firebase_auth.FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return null;
    final uid = firebaseUser.uid;
    final authService = AuthService();

    Future<bool> hasSeenRaeGate() async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool('$_raeProfileGateSeenPrefix$uid') ?? false;
    }

    // -- 1. Fast path: SharedPreferences (set during login, no network needed)
    final cachedRole = await AuthService().getCachedRole();
    if (cachedRole != null) {
      debugPrint('✅ Role loaded from cache: $cachedRole');

      bool needsProfileGate = false;
      if (cachedRole == 'RAE' && !(await hasSeenRaeGate())) {
        final forced = await authService.shouldForceRaeProfileCompletion(uid);
        if (forced) {
          needsProfileGate = true;
        } else {
          try {
            final supabase = Supabase.instance.client;
            final quickProfile = await supabase
                .from('profiles')
                .select('district')
                .eq('uid', uid)
                .maybeSingle()
                .timeout(const Duration(seconds: 3));
            final district = quickProfile?['district']?.toString().trim() ?? '';
            needsProfileGate = district.isEmpty;
          } catch (_) {
            needsProfileGate = false;
          }
        }
      }

      // Kick off background sync (doesn't block routing)
      OfflineSyncService().syncAll(uid).ignore();
      return {
        'role': cachedRole,
        'uid': uid,
        '__forceRaeProfileCompletion': needsProfileGate,
      };
    }

    // -- 2. Fallback: fetch from Supabase (first install or cache cleared)
    final supabase = Supabase.instance.client;
    try {
      final response = await supabase
          .from('profiles')
          .select()
          .eq('uid', uid)
          .maybeSingle()
          .timeout(const Duration(seconds: 5));

      if (response != null && response['role'] != null) {
        // Populate cache from Supabase result so future launches are instant
        await AuthService().cacheRole(response['role'].toString());
        debugPrint('✅ Role loaded from Supabase: ${response['role']}');
        // Background sync
        OfflineSyncService().syncAll(uid).ignore();
      }

      if (response == null) return null;

      final role = response['role']?.toString() ?? 'RAE';
      bool needsProfileGate = false;
      if (role == 'RAE' && !(await hasSeenRaeGate())) {
        final forced = await authService.shouldForceRaeProfileCompletion(uid);
        if (forced) {
          needsProfileGate = true;
        } else {
          final district = response['district']?.toString().trim() ?? '';
          needsProfileGate = district.isEmpty;
        }
      }

      return {
        ...response,
        '__forceRaeProfileCompletion': needsProfileGate,
      };
    } catch (e) {
      debugPrint('⚠️ Error fetching profile from Supabase: $e');
      // Return null — the switch default below will show a "role unknown" screen
      // rather than silently falling back to RAE.
      return null;
    }
  }
}

class _MandatoryProfileCompletionGate extends StatefulWidget {
  const _MandatoryProfileCompletionGate({
    required this.role,
    required this.dashboard,
  });

  final String role;
  final Widget dashboard;

  @override
  State<_MandatoryProfileCompletionGate> createState() =>
      _MandatoryProfileCompletionGateState();
}

class _MandatoryProfileCompletionGateState
    extends State<_MandatoryProfileCompletionGate> {
  static const _raeProfileGateSeenPrefix = 'rae_profile_gate_seen_';
  bool _navigated = false;

  Future<void> _markRaeGateSeen() async {
    final uid = firebase_auth.FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('$_raeProfileGateSeenPrefix$uid', true);
  }

  @override
  Widget build(BuildContext context) {
    return ProfileScreen(
      requireCompletion: true,
      onCompleted: () async {
        if (_navigated) return;
        _navigated = true;
        final uid = firebase_auth.FirebaseAuth.instance.currentUser?.uid;
        if (uid != null && uid.isNotEmpty) {
          await AuthService().clearForceRaeProfileCompletion(uid);
        }
        await _markRaeGateSeen();
        if (!mounted) return;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => widget.dashboard),
          );
        });
      },
    );
  }
}

/// Dashboard Shell - Main container for authenticated users
class DashboardShell extends StatelessWidget {
  final String title;
  final Widget child;

  const DashboardShell({super.key, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();
    final user = firebase_auth.FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: TextLocalized(title),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          // User info badge
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Center(
              child: Chip(
                avatar: const Icon(Icons.person, size: 18),
                label: TextLocalized(
                  user?.phoneNumber ?? 'User',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
          // Sign out button
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              // Show confirmation dialog
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const TextLocalized('Sign Out'),
                  content: const TextLocalized(
                    'Are you sure you want to sign out?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const TextLocalized('Cancel'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const TextLocalized('Sign Out'),
                    ),
                  ],
                ),
              );

              if (confirmed == true && context.mounted) {
                try {
                  await authService.signOut();
                  // AuthWrapper will automatically navigate to LoginScreen
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: TextLocalized('Error signing out: $e')),
                    );
                  }
                }
              }
            },
            tooltip: 'Sign Out',
          ),
        ],
      ),
      body: child,
      // TODO: Add navigation drawer or bottom navigation
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            DrawerHeader(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.inversePrimary,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  const CircleAvatar(
                    radius: 30,
                    child: Icon(Icons.person, size: 30),
                  ),
                  const SizedBox(height: 8),
                  TextLocalized(
                    user?.phoneNumber ?? 'User',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const TextLocalized(
                    'Role: RAE',
                    style: TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.dashboard),
              title: const TextLocalized('Dashboard'),
              selected: true,
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.person),
              title: const TextLocalized('Profile'),
              onTap: () {
                Navigator.pop(context);
                // TODO: Navigate to profile screen
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const TextLocalized(
                'Sign Out',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () async {
                Navigator.pop(context);
                await authService.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Login Screen - Entry point for unauthenticated users
/// TODO: Move to separate file: lib/screens/auth/login_screen.dart
class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              Colors.white,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Logo/Icon
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                    ),
                    child: ClipOval(
                      child: Image.asset('assets/logo.png', fit: BoxFit.cover),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // App Title
                  const TextLocalized(
                    'TRA FPCL',
                    style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextLocalized(
                    'Sign in to continue',
                    style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 48),

                  // Info Card
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 48,
                            color: Colors.blue,
                          ),
                          const SizedBox(height: 16),
                          const TextLocalized(
                            'Phone Authentication',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextLocalized(
                            'We\'ll send you an OTP to verify your phone number',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Login Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PhoneLoginScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.phone),
                      label: const TextLocalized(
                        'Sign In with Phone',
                        style: TextStyle(fontSize: 16),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Development Note
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.orange.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.code, color: Colors.orange, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextLocalized(
                            'TODO: Implement phone number input and OTP verification screens',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
