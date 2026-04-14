import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/dashboard/delivery_partner_dashboard.dart';
import 'package:tra_fpcl_app/services/delivery_service.dart';
import 'package:tra_fpcl_app/services/location_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Dashboard Tests
// ---------------------------------------------------------------------------

class FakeLocationService extends Fake implements LocationService {
  @override
  Future<void> dispose() async {}
}

class FakeDeliveryService extends Fake implements DeliveryService {
  final List<Map<String, dynamic>> pendingDeliveries;
  final List<Map<String, dynamic>> recentDeliveries;
  final DeliveryStats stats;

  FakeDeliveryService({
    this.pendingDeliveries = const [],
    this.recentDeliveries = const [],
    this.stats = const DeliveryStats(pendingDeliveries: 0, confirmedToday: 0),
  });

  @override
  Future<List<Map<String, dynamic>>> getPendingDeliveries() async => pendingDeliveries;

  @override
  Future<List<Map<String, dynamic>>> getRecentDeliveries({int limit = 10}) async => recentDeliveries;

  @override
  Future<DeliveryStats> getStats() async => stats;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen({
  List<Map<String, dynamic>>? pendingDeliveries,
  List<Map<String, dynamic>>? recentDeliveries,
  DeliveryStats? stats,
  Map<String, dynamic>? profileData,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: DeliveryPartnerDashboard(
      partnerUid: 'test-partner-uid',
      initialProfileData: profileData ?? {'name': 'Fast Logistics'},
      deliveryService: FakeDeliveryService(
        pendingDeliveries: pendingDeliveries ?? [],
        recentDeliveries: recentDeliveries ?? [],
        stats: stats ?? const DeliveryStats(pendingDeliveries: 0, confirmedToday: 0),
      ),
      locationService: FakeLocationService(),
    ),
  );
}

Future<void> pumpScreen(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump();
  await tester.pump();
}

void main() {
  group('DeliveryPartnerDashboard Widget Tests', () {
    testWidgets('renders header with profile name', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(profileData: {'name': 'Express Couriers'}),
      );

      expect(find.textContaining('Express Couriers'), findsWidgets);
      expect(find.text('Delivery Partner'), findsOneWidget);
    });

    testWidgets('renders stat cards correctly', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(
          stats: const DeliveryStats(pendingDeliveries: 12, confirmedToday: 5),
        ),
      );

      expect(find.text('12'), findsWidgets);
      expect(find.text('5'), findsOneWidget);
    });

    testWidgets('empty pending deliveries elegantly shows placeholder', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(pendingDeliveries: []),
      );

      expect(find.textContaining('No pending deliveries'), findsOneWidget);
    });
  });
}
