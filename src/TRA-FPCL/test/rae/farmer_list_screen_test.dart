import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/rae/farmer_list_screen.dart';
import 'package:tra_fpcl_app/services/farmer_service.dart';

// ---------------------------------------------------------------------------
// Fake FarmerService for widget tests
// ---------------------------------------------------------------------------

class FakeFarmerService extends Fake implements FarmerService {
  final List<Farmer> _data;

  FakeFarmerService(this._data);

  @override
  Stream<List<Farmer>> farmersStream(String raeUid) =>
      // valueStream ensures every new subscription immediately gets the data,
      // even after setState-driven StreamBuilder re-subscriptions.
      Stream<List<Farmer>>.multi((c) {
        c.add(_data);
        c.close();
      });
}


// ---------------------------------------------------------------------------
// Helper to build the FarmerListScreen with a fake service
// ---------------------------------------------------------------------------

Widget buildScreen(List<Farmer> farmers) {
  return MaterialApp(
    localizationsDelegates: [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: FarmerListScreen(
      farmerService: FakeFarmerService(farmers),
      raeUid: 'test-rae-uid',
    ),
  );
}

/// Pumps three frames: initial layout → stream microtask → next microtask.
Future<void> pumpScreen(WidgetTester tester, List<Farmer> farmers) async {
  await tester.pumpWidget(buildScreen(farmers));
  // Let the stream value propagate through the microtask queue
  await tester.pump();
  await tester.pump();
}

// ---------------------------------------------------------------------------
// Helper to create a Farmer from simple params
// ---------------------------------------------------------------------------

Farmer _make({
  required String id,
  required String name,
  required String village,
  String phone = '',
  List<Map<String, dynamic>>? crops,
}) {
  return Farmer.fromMap({
    'id': id,
    'rae_uid': 'test-rae-uid',
    'name': name,
    'village': village,
    'phone': phone,
    'crops': jsonEncode(crops ?? [{'crop_type': 'Cotton', 'land_area': 2.0}]),
    'created_at': '2024-01-01T00:00:00.000Z',
  });
}

void main() {
  // -------------------------------------------------------------------------
  // Empty state
  // -------------------------------------------------------------------------
  group('FarmerListScreen — empty state', () {
    testWidgets('shows "No farmers registered yet" when list is empty',
        (tester) async {
      await pumpScreen(tester, []);
      expect(find.text('No farmers registered yet'), findsOneWidget);
    });

    testWidgets('shows Register Farmer FAB when list is empty', (tester) async {
      await pumpScreen(tester, []);
      expect(find.text('Register Farmer'), findsOneWidget);
    });

    testWidgets('does NOT show stats row when list is empty', (tester) async {
      await pumpScreen(tester, []);
      expect(find.text('Farmers'), findsNothing);
    });
  });

  // -------------------------------------------------------------------------
  // Non-empty list rendering
  // -------------------------------------------------------------------------
  group('FarmerListScreen — farmer list rendering', () {
    late List<Farmer> farmers;

    setUp(() {
      farmers = [
        _make(
          id: '1',
          name: 'Ravi Kumar',
          village: 'Nandyal',
          phone: '+919876543210',
          crops: [
            {'crop_type': 'Cotton', 'land_area': 2.5},
            {'crop_type': 'Rice', 'land_area': 1.5},
          ],
        ),
        _make(id: '2', name: 'Siva Reddy', village: 'Kurnool'),
      ];
    });

    testWidgets('renders farmer names', (tester) async {
      await pumpScreen(tester, farmers);
      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Siva Reddy'), findsOneWidget);
    });

    testWidgets('shows stats row with correct farmer count', (tester) async {
      await pumpScreen(tester, farmers);
      // Stats chips show the count value (at least one widget with "2")
      expect(find.text('2'), findsWidgets);
    });

    testWidgets('shows correct total acres in stats row', (tester) async {
      await pumpScreen(tester, farmers);
      // Ravi: 4.0 acres, Siva: 2.0 acres → total 6.0
      expect(find.text('6.0'), findsOneWidget);
    });

    testWidgets('shows search bar when farmers exist', (tester) async {
      await pumpScreen(tester, farmers);
      expect(find.byType(TextField), findsOneWidget);
    });
  });

  // -------------------------------------------------------------------------
  // Search filter behaviour
  // -------------------------------------------------------------------------
  group('FarmerListScreen — search filter', () {
    late List<Farmer> farmers;

    setUp(() {
      farmers = [
        _make(id: '1', name: 'Ravi Kumar', village: 'Nandyal'),
        _make(id: '2', name: 'Siva Reddy', village: 'Kurnool'),
        _make(
          id: '3',
          name: 'Anand Rao',
          village: 'Tirupati',
          crops: [{'crop_type': 'Groundnut', 'land_area': 3.0}],
        ),
      ];
    });

    /// Helper: invoke onChanged directly to bypass off-screen / focus issues
    Future<void> enterSearch(WidgetTester tester, String query) async {
      final textField = tester.widget<TextField>(find.byType(TextField));
      textField.onChanged?.call(query);
      await tester.pump();
      await tester.pump();
    }

    testWidgets('search by name filters to matching farmer only',
        (tester) async {
      await pumpScreen(tester, farmers);
      await enterSearch(tester, 'Ravi');

      expect(find.text('Ravi Kumar'), findsOneWidget);
      expect(find.text('Siva Reddy'), findsNothing);
      expect(find.text('Anand Rao'), findsNothing);
    });

    testWidgets('search by village filters correctly', (tester) async {
      await pumpScreen(tester, farmers);
      await enterSearch(tester, 'Kurnool');

      expect(find.text('Siva Reddy'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsNothing);
    });

    testWidgets('search by crop type filters correctly', (tester) async {
      await pumpScreen(tester, farmers);
      await enterSearch(tester, 'Groundnut');

      expect(find.text('Anand Rao'), findsOneWidget);
      expect(find.text('Ravi Kumar'), findsNothing);
    });

    testWidgets('search with no match shows "No farmers match" message',
        (tester) async {
      await pumpScreen(tester, farmers);
      await enterSearch(tester, 'zzznomatch');

      expect(find.textContaining('No farmers match'), findsOneWidget);
    });

    testWidgets('search is case-insensitive', (tester) async {
      await pumpScreen(tester, farmers);
      await enterSearch(tester, 'ravi');

      expect(find.text('Ravi Kumar'), findsOneWidget);
    });

    testWidgets('clearing search restores full list', (tester) async {
      await pumpScreen(tester, farmers);

      await enterSearch(tester, 'Ravi');
      expect(find.text('Siva Reddy'), findsNothing);

      // Clear by typing empty string
      await enterSearch(tester, '');
      expect(find.text('Siva Reddy'), findsOneWidget);
    });
  });
}
