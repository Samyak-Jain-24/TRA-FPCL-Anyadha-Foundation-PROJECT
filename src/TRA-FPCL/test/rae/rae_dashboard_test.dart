import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/dashboard/rae_dashboard.dart';
import 'package:tra_fpcl_app/services/farmer_service.dart';
import 'package:tra_fpcl_app/services/advisory_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Dashboard Tests
// ---------------------------------------------------------------------------

class FakeFarmerService extends Fake implements FarmerService {
  final List<Farmer> data;
  FakeFarmerService(this.data);

  @override
  Stream<List<Farmer>> farmersStream(String raeUid) =>
      Stream<List<Farmer>>.multi((c) {
        c.add(data);
        c.close();
      });
}

class FakeAdvisoryService extends Fake implements AdvisoryService {
  @override
  Stream<List<Advisory>> advisoriesBySmeStream(String smeUid) =>
      Stream<List<Advisory>>.multi((c) {
        c.add([]);
        c.close();
      });

  @override
  Stream<List<Advisory>> advisoriesForDistrictStream(String district) =>
      Stream<List<Advisory>>.multi((c) {
        c.add([]);
        c.close();
      });
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen({
  List<Farmer>? farmers,
  List<Map<String, dynamic>>? orders,
  List<Map<String, dynamic>>? conversations,
  Map<String, dynamic>? profileData,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: RAEDashboard(
      raeUid: 'test-rae-uid',
      initialProfileData: profileData != null
          ? {...profileData, 'district': profileData['district'] ?? 'Hyderabad'}
          : {'name': 'Test RAE', 'district': 'Hyderabad'},
      farmerService: FakeFarmerService(farmers ?? []),
      advisoryService: FakeAdvisoryService(),
      ordersStream: Stream.value(orders ?? []).asBroadcastStream(),
      conversationsStream: Stream.value(conversations ?? []).asBroadcastStream(),
      notificationsStream: const Stream.empty(),
    ),
  );
}

Future<void> pumpScreen(WidgetTester tester, Widget widget) async {
  await tester.pumpWidget(widget);
  await tester.pump();
  await tester.pump();
}

void main() {
  group('RAEDashboard Widget Tests', () {
    testWidgets('renders header with profile name', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(profileData: {'name': 'Suresh RAE'}),
      );

      expect(find.textContaining('Suresh RAE'), findsWidgets);
      expect(find.text('RAE Dashboard'), findsOneWidget);
    });

    testWidgets('renders stat cards correctly with parsed count values', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(
          orders: [
            {'id': '1', 'rae_uid': 'test-rae-uid', 'status': 'pending', 'total_amount': 500},
            {'id': '2', 'rae_uid': 'test-rae-uid', 'status': 'delivered', 'total_amount': 1500},
            {'id': '3', 'rae_uid': 'test-rae-uid', 'status': 'shipped', 'total_amount': 250},
          ],
        ),
      );

      // Active Orders: pending, shipped (2 active orders)
      expect(find.text('2'), findsWidgets);
      // Total Orders: 3
      expect(find.text('3'), findsWidgets);
      // This Month Value: 500 + 1500 + 250 = 2250 -> formatted as 2.3K
      expect(find.textContaining('2.3K'), findsWidgets);
    });

    testWidgets('empty Farmers elegantly shows CTA', (tester) async {
      await pumpScreen(tester, buildScreen(farmers: []));
      expect(find.textContaining('Register Your First Farmer'), findsOneWidget);
    });

    // -----------------------------------------------------------------------
    // Regression: sections must NOT disappear on transient empty stream emit
    // -----------------------------------------------------------------------

    testWidgets(
        'OTP section stays visible when stream transiently emits empty list',
        (tester) async {
      final controller = StreamController<List<Map<String, dynamic>>>.broadcast();

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RAEDashboard(
          raeUid: 'test-rae-uid',
          initialProfileData: const {'name': 'Test RAE', 'district': 'Hyderabad'},
          farmerService: FakeFarmerService([]),
          advisoryService: FakeAdvisoryService(),
          ordersStream: controller.stream,
          conversationsStream: const Stream.empty(),
          notificationsStream: const Stream.empty(),
        ),
      ));

      // 1. Emit a dispatched order with OTP → section should appear.
      controller.add([
        {
          'id': 'ord-abc123',
          'rae_uid': 'test-rae-uid',
          'status': 'dispatched',
          'delivery_otp': '8421',
          'total_amount': 1200,
        },
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('Share OTP with Delivery Partner'), findsOneWidget);
      expect(find.text('8421'), findsOneWidget);

      // 2. Stream transiently emits empty list (simulates Supabase reconnect).
      controller.add([]);
      await tester.pump();
      await tester.pump();

      // Section must still be visible thanks to the cached value.
      expect(find.text('Share OTP with Delivery Partner'), findsOneWidget);
      expect(find.text('8421'), findsOneWidget);

      await controller.close();
    });

    testWidgets(
        'Conversations section stays visible when stream transiently emits empty list',
        (tester) async {
      final controller = StreamController<List<Map<String, dynamic>>>.broadcast();

      await tester.pumpWidget(MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: RAEDashboard(
          raeUid: 'test-rae-uid',
          initialProfileData: const {'name': 'Test RAE', 'district': 'Hyderabad'},
          farmerService: FakeFarmerService([]),
          advisoryService: FakeAdvisoryService(),
          ordersStream: const Stream.empty(),
          conversationsStream: controller.stream,
          notificationsStream: const Stream.empty(),
        ),
      ));

      // 1. Emit an active conversation → section should appear.
      controller.add([
        {
          'id': 'conv-xyz',
          'rae_uid': 'test-rae-uid',
          'status': 'active',
          'last_message': 'Hello!',
          'last_message_at': '2026-04-17T10:00:00Z',
        },
      ]);
      await tester.pump();
      await tester.pump();
      expect(find.text('My Advisory Conversations'), findsOneWidget);

      // 2. Stream transiently emits empty list (simulates Supabase reconnect).
      controller.add([]);
      await tester.pump();
      await tester.pump();

      // Section must still be visible thanks to the cached value.
      expect(find.text('My Advisory Conversations'), findsOneWidget);

      await controller.close();
    });
  });
}
