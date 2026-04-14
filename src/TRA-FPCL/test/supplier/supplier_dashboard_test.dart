import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/dashboard/supplier_dashboard.dart';
import 'package:tra_fpcl_app/services/supplier_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Dashboard Tests
// ---------------------------------------------------------------------------

class FakeSupplierService extends Fake implements SupplierService {
  final Map<String, String> profileData;
  final SupplierStats stats;
  final List<BulkPurchaseOrder> bulkOrders;
  final SupplierPerformance performance;

  FakeSupplierService({
    this.profileData = const {'name': 'Test Supplier', 'supplierId': 'SUP-123'},
    this.stats = const SupplierStats(),
    this.bulkOrders = const [],
    this.performance = const SupplierPerformance(
        bulkPosProcessed: 0, totalRaeOrders: 0, onTimeDeliveryRate: 100, thisMonthRevenue: 0),
  });

  @override
  Future<Map<String, String>> getSupplierProfile(String uid) async => profileData;

  @override
  Future<SupplierStats> getStats(String uid) async => stats;

  @override
  Future<List<BulkPurchaseOrder>> getBulkOrders(String uid) async => bulkOrders;

  @override
  Future<SupplierPerformance> getPerformance(String uid) async => performance;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen({
  Map<String, String>? profileData,
  SupplierStats? stats,
  List<BulkPurchaseOrder>? bulkOrders,
  SupplierPerformance? performance,
}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: SupplierDashboard(
      supplierUid: 'test-supplier-uid',
      supplierService: FakeSupplierService(
        profileData: profileData ?? {'name': 'AgriCorp', 'supplierId': 'SUP-001'},
        stats: stats ?? const SupplierStats(),
        bulkOrders: bulkOrders ?? [],
        performance: performance ??
            const SupplierPerformance(
                bulkPosProcessed: 0, totalRaeOrders: 0, onTimeDeliveryRate: 100, thisMonthRevenue: 0),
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
  group('SupplierDashboard Widget Tests', () {
    testWidgets('renders header with profile name', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(profileData: {'name': 'Global Agro', 'supplierId': 'SUP-111'}),
      );

      expect(find.textContaining('Global Agro'), findsWidgets);
      expect(find.text('Supplier Portal'), findsOneWidget);
    });

    testWidgets('renders stat cards correctly', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(
          stats: const SupplierStats(bulkPos: 10, raeOrders: 100, inTransit: 5, pendingInvoices: 2),
        ),
      );

      expect(find.text('10'), findsWidgets);
      expect(find.text('100'), findsOneWidget); // On-Time Delivery Rate default 100 might also show up
      expect(find.text('5'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('empty bulk orders elegantly shows placeholder', (tester) async {
      await pumpScreen(
        tester,
        buildScreen(bulkOrders: []),
      );

      expect(find.textContaining('No purchase orders yet'), findsOneWidget);
    });
  });
}
