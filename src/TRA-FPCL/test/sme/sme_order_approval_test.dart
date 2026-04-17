import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/sme/sme_order_approval_screen.dart';
import 'package:tra_fpcl_app/services/sme_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Testing Profile and Approval Screen
// ---------------------------------------------------------------------------

class FakeSmeService extends Fake implements SmeService {
  final Map<String, String> profileData;
  final List<Map<String, dynamic>> pendingOrders;
  bool approveCalled = false;
  bool rejectCalled = false;

  FakeSmeService({
    this.profileData = const {'name': 'Test Advisor', 'district': 'Visakhapatnam'},
    this.pendingOrders = const [],
  });

  @override
  Future<Map<String, String>> getSmeProfile(String uid) async => profileData;

  @override
  Future<Map<String, dynamic>?> getRaeProfile(String raeUid) async => {
        'name': 'RAE Agent',
        'district': 'Visakhapatnam',
      };

  @override
  Future<int> getOrderItemsCount(String orderId) async => 5;

  @override
  Future<List<dynamic>> getPendingOrdersForDistrict(String smeDistrict) async =>
      pendingOrders;

  @override
  Future<void> approveOrder(String orderId, String smeUid, String smeName) async {
    approveCalled = true;
  }

  @override
  Future<void> rejectOrder(String orderId, String reason) async {
    rejectCalled = true;
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen(FakeSmeService service) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: SmeOrderApprovalScreen(
      smeService: service,
      smeUid: 'test-uid',
    ),
  );
}

void main() {
  group('SmeOrderApprovalScreen Widget Tests', () {
    testWidgets('shows empty state when no orders', (tester) async {
      await tester.pumpWidget(buildScreen(FakeSmeService()));
      await tester.pumpAndSettle();

      expect(find.text('No pending orders'), findsOneWidget);
    });

    testWidgets('renders list of pending orders and totals accurately', (tester) async {
      final fakeOrders = [
        {
          'id': 'uuid-1234-abcd',
          'rae_uid': 'rae-1',
          'status': 'pending',
          'total_amount': 250.75, // Testing formatting
          'created_at': DateTime.now().toIso8601String(),
        }
      ];

      final service = FakeSmeService(pendingOrders: fakeOrders);
      await tester.pumpWidget(buildScreen(service));
      await tester.pumpAndSettle();

      // Expecting standard ID prefixing 'ORDU' for 'uuid-1234...'
      expect(find.text('ORDUUID1'), findsOneWidget);
      expect(find.text('RAE Agent'), findsWidgets); // fallback profile logic
      // Should correctly format to 2 decimal places
      expect(find.text('₹250.75'), findsOneWidget);
    });

    testWidgets('Approve buttons open modal and call service correctly', (tester) async {
      final fakeOrders = [
        {
          'id': 'uuid-1234',
          'rae_uid': 'rae-1',
          'status': 'pending',
          'total_amount': 250.75,
          'created_at': DateTime.now().toIso8601String(),
        }
      ];

      final service = FakeSmeService(pendingOrders: fakeOrders);
      await tester.pumpWidget(buildScreen(service));
      await tester.pumpAndSettle();

      // Tap the approve button
      await tester.tap(find.byIcon(Icons.check_circle));
      await tester.pumpAndSettle(); // Allow dialog to open

      expect(find.text('Approve Order').first, findsWidgets); // Header & Dialog Title

      // Confrim approval dialog
      await tester.tap(find.text('Approve').last);
      await tester.pumpAndSettle();

      expect(service.approveCalled, isTrue);
    });
  });
}
