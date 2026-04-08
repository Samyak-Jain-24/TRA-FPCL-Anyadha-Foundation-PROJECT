import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/l10n/app_localizations.dart';
import 'package:tra_fpcl_app/screens/dashboard/sme_dashboard.dart';
import 'package:tra_fpcl_app/services/sme_service.dart';
import 'package:tra_fpcl_app/services/advisory_service.dart';

// ---------------------------------------------------------------------------
// Fake Services for Dashboard Tests
// ---------------------------------------------------------------------------

class FakeAdvisoryService extends Fake implements AdvisoryService {
  @override
  Stream<List<Advisory>> advisoriesBySmeStream(String smeUid) =>
      Stream<List<Advisory>>.multi((c) {
        c.add([]);
        c.close();
      });
}

class FakeSmeService extends Fake implements SmeService {
  final Map<String, String> profileData;
  final SmeDashboardStats dashboardStats;
  final List<ConversationItem> activeConversations;
  final List<ConversationItem> pendingRequests;
  final List<IssueItem> activeIssues;
  final List<OnboardedRae> myRaes;
  final SmeDistrictPerformance performance;
  final SmeActivityLog activityLog;

  FakeSmeService({
    this.profileData = const {'name': 'Test Advisor', 'district': 'Test District'},
    this.dashboardStats = const SmeDashboardStats(
      activeRaes: 4, openChats: 2, resolvedIssues: 1, districtOrders: 10),
    this.activeConversations = const [],
    this.pendingRequests = const [],
    this.activeIssues = const [],
    this.myRaes = const [],
    this.performance = const SmeDistrictPerformance(
      totalOrdersThisMonth: 10,
      activeRaes: 4,
      totalRaes: 50,
      villagesCovered: 20,
      farmersServed: 100,
    ),
    this.activityLog = const SmeActivityLog(
      chatsResolved: 5, issuesHandled: 5, raesMentored: 10,
    ),
  });

  @override
  Future<Map<String, String>> getSmeProfile(String uid) async => profileData;

  @override
  Future<Map<String, dynamic>?> getRaeProfile(String raeUid) async => null;

  @override
  Future<int> getOrderItemsCount(String orderId) async => 0;

  @override
  Future<SmeDashboardStats> getDashboardStats(String smeUid) async => dashboardStats;

  @override
  Stream<List<ConversationItem>> conversationsStream(String smeUid) =>
      Stream<List<ConversationItem>>.multi((c) {
        c.add(activeConversations);
        c.close();
      });

  @override
  int countUnread(List<ConversationItem> conversations) {
    return conversations.where((c) => c.unreadCount > 0).length;
  }

  @override
  Stream<List<ConversationItem>> pendingRequestsStream(String smeDistrict) =>
      Stream<List<ConversationItem>>.multi((c) {
        c.add(pendingRequests);
        c.close();
      });

  @override
  Stream<List<IssueItem>> issuesStream(String smeUid) =>
      Stream<List<IssueItem>>.multi((c) {
        c.add(activeIssues);
        c.close();
      });

  @override
  Future<int> getPendingOrdersCount(String smeDistrict) async => 2;

  @override
  Stream<List<OnboardedRae>> myRaesStream(String smeUid) =>
      Stream<List<OnboardedRae>>.multi((c) {
        c.add(myRaes);
        c.close();
      });

  @override
  Future<SmeDistrictPerformance> getDistrictPerformance(String smeUid) async => performance;

  @override
  Future<SmeActivityLog> getActivityLog(String smeUid) async => activityLog;
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

Widget buildScreen({FakeSmeService? service, FakeAdvisoryService? advisoryService}) {
  return MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: SMEDashboard(
      smeService: service ?? FakeSmeService(),
      advisoryService: advisoryService ?? FakeAdvisoryService(),
      smeUid: 'test-sme-uid',
    ),
  );
}

Future<void> pumpScreen(WidgetTester tester, FakeSmeService service) async {
  await tester.pumpWidget(buildScreen(service: service));
  await tester.pump();
  await tester.pump();
}

void main() {
  group('SMEDashboard Widget Tests', () {
    testWidgets('renders header with profile name and district', (tester) async {
      await pumpScreen(
        tester,
        FakeSmeService(
          profileData: {'name': 'Ramesh', 'district': 'Vizag'},
        ),
      );

      expect(find.textContaining('Ramesh'), findsWidgets);
      expect(find.textContaining('Vizag'), findsWidgets);
      expect(find.text('District Advisor Portal'), findsOneWidget);
    });

    testWidgets('renders stat cards correctly with parsed count values', (tester) async {
      await pumpScreen(
        tester,
        FakeSmeService(
          dashboardStats: const SmeDashboardStats(
            activeRaes: 15,
            openChats: 42,
            resolvedIssues: 3,
            districtOrders: 99,
          ),
        ),
      );

      expect(find.text('15'), findsWidgets); // 15 can appear in header or active RAEs
      expect(find.text('42'), findsOneWidget); // Open Chats
      expect(find.text('3'), findsOneWidget); // Resolved issues
      expect(find.text('99'), findsOneWidget); // District Orders
    });

    testWidgets('empty RAEs gracefully shows "No RAEs onboarded yet"', (tester) async {
      await pumpScreen(tester, FakeSmeService(myRaes: []));
      expect(find.textContaining('No RAEs onboarded yet'), findsOneWidget);
    });

    testWidgets('non-empty RAEs renders list', (tester) async {
      await pumpScreen(
        tester,
        FakeSmeService(
          myRaes: [
            OnboardedRae(
              uid: 'pre_rae_1',
              name: 'Suresh RAE',
              phone: '9876543210',
              village: 'XYZ',
              mandal: 'XYZ',
              district: 'Vizag',
              createdAt: DateTime.now(),
            )
          ],
        ),
      );

      expect(find.textContaining('Suresh RAE'), findsOneWidget);
    });

    testWidgets('active conversations showing correct unread tags', (tester) async {
      await pumpScreen(
        tester,
        FakeSmeService(
          activeConversations: [
            ConversationItem(
              id: '1',
              raeUid: '1',
              raeName: 'Kalyan',
              raeCode: 'C1',
              raeDistrict: 'Kurnool',
              status: 'active',
              lastMessage: 'Help me',
              lastMessageAt: DateTime.now(),
              unreadCount: 5,
              isResolved: false,
            )
          ],
        ),
      );

      expect(find.textContaining('1 New'), findsWidgets); // The section header tag "1 New" (from countUnread = 1 chat with unread)
      expect(find.textContaining('5'), findsWidgets); // The badge inside the ListTile
    });
  });
}
