import 'package:flutter_test/flutter_test.dart';
import 'package:tra_fpcl_app/services/sme_service.dart';

void main() {
  group('SME Models Parsing Tests', () {
    test('ConversationItem.fromMap parses standard payload perfectly', () {
      final map = {
        'id': 'conv_123',
        'rae_uid': 'rae_999',
        'sme_uid': 'sme_444',
        'rae_name': 'Rahul RAE',
        'rae_code': 'RAE-HYD',
        'rae_district': 'Hyderabad',
        'status': 'active',
        'last_message': 'Hello Sir',
        'last_message_at': '2025-05-01T10:00:00.000Z',
        'unread_count': 2,
        'is_resolved': false,
      };

      final item = ConversationItem.fromMap(map);

      expect(item.id, 'conv_123');
      expect(item.raeUid, 'rae_999');
      expect(item.smeUid, 'sme_444');
      expect(item.raeName, 'Rahul RAE');
      expect(item.raeCode, 'RAE-HYD');
      expect(item.raeDistrict, 'Hyderabad');
      expect(item.status, 'active');
      expect(item.lastMessage, 'Hello Sir');
      expect(item.lastMessageAt.year, 2025);
      expect(item.unreadCount, 2);
      expect(item.isResolved, false);
      expect(item.isActive, isTrue);
      expect(item.isPending, isFalse);
    });

    test('ConversationItem.fromMap handles missing/null values with defaults', () {
      final map = <String, dynamic>{};
      final item = ConversationItem.fromMap(map);

      expect(item.id, '');
      expect(item.raeUid, '');
      expect(item.smeUid, null); // Pending reqs might have no SME
      expect(item.status, 'pending');
      expect(item.unreadCount, 0);
      expect(item.isResolved, false);
      expect(item.isPending, isTrue);
      expect(item.isActive, isFalse);
    });

    test('IssueItem.fromMap parses standard payload', () {
      final map = {
        'id': 'issue_001',
        'rae_uid': 'uid_1',
        'sme_uid': 'uid_2',
        'rae_name': 'Raju',
        'title': 'App Crashing',
        'description': 'It crashes on click',
        'status': 'resolved',
        'priority': 'high',
        'created_at': '2025-01-01T00:00:00.000Z',
      };

      final issue = IssueItem.fromMap(map);

      expect(issue.id, 'issue_001');
      expect(issue.title, 'App Crashing');
      expect(issue.status, 'resolved');
      expect(issue.priority, 'high');
      expect(issue.createdAt.day, 1);
    });

    test('IssueItem.fromMap assigns default properties for missing fields', () {
      final map = <String, dynamic>{};
      final issue = IssueItem.fromMap(map);

      expect(issue.status, 'open');
      expect(issue.priority, 'medium');
    });

    test('OnboardedRae.fromMap maps correctly', () {
      final map = {
        'uid': 'pre_rae_123',
        'name': 'New RAE',
        'phone': '9988776655',
        'village': 'Vil',
        'mandal': 'Man',
        'district': 'Dist',
        'email': 'a@b.com',
        'created_at': '2026-01-01T00:00:00.000Z',
      };

      final rae = OnboardedRae.fromMap(map);
      expect(rae.uid, 'pre_rae_123');
      expect(rae.email, 'a@b.com');
      expect(rae.district, 'Dist');
    });
  });
}
