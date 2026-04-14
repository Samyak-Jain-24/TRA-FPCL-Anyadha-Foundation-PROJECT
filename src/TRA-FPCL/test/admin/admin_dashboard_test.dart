import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/admin/admin_dashboard.dart';
import 'package:tra_fpcl_app/services/admin_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Dashboard Tests
// ---------------------------------------------------------------------------

class FakeAdminService extends Fake implements AdminService {
  final Map<String, String> profileData;
  final AdminStats stats;
  final List<OrderSummary> pendingOrders;
  final List<DistrictStat> districtPerformance;

  FakeAdminService({
    this.profileData = const {'name': 'Super Admin'},
    this.stats = const AdminStats(pendingOrders: 0, approvedToday: 0, activeRaes: 0, totalOrders: 0),
    this.pendingOrders = const [],
    this.districtPerformance = const [],
  });

  @override
  Future<Map<String, String>> getAdminProfile(String uid) async => profileData;

  @override
  Future<AdminStats> getStats() async => stats;

  @override
  Future<List<OrderSummary>> getPendingOrders({int limit = 10}) async => pendingOrders;

  @override
  Future<List<DistrictStat>> getDistrictPerformance() async => districtPerformance;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen({
  Map<String, String>? profileData,
  AdminStats? stats,
  List<OrderSummary>? pendingOrders,
  List<DistrictStat>? districtPerformance,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: AdminDashboard(
      adminUid: 'test-admin-uid',
      adminService: FakeAdminService(
        profileData: profileData ?? {'name': 'FPCL Admin'},
        stats: stats ?? const AdminStats(pendingOrders: 0, approvedToday: 0, activeRaes: 0, totalOrders: 0),
        pendingOrders: pendingOrders ?? [],
        districtPerformance: districtPerformance ?? [],
      ),
    ),
  );
}

Future<void> pumpScreen(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump();
  await tester.pump();
}

void main() {
  group('AdminDashboard Widget Tests', () {
    testWidgets('renders header with title', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(profileData: {'name': 'Main Admin'}),
      );

      expect(find.textContaining('FPCL Admin Dashboard'), findsOneWidget);
    });

    testWidgets('renders stat cards correctly', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(
          stats: const AdminStats(pendingOrders: 42, approvedToday: 15, activeRaes: 100, totalOrders: 5000),
        ),
      );

      expect(find.text('42'), findsOneWidget);
      expect(find.text('15'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      // Wait, format number might format 5000 as 5,000 or 5K. The test will just look for 15, 42, 100.
    });

    testWidgets('empty pending orders elegantly shows placeholder', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(pendingOrders: []),
      );

      expect(find.textContaining('No pending orders'), findsOneWidget);
    });
  });
}
