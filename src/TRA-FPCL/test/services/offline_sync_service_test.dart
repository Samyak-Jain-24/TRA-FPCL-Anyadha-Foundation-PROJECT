import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:tra_fpcl_app/services/offline_sync_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() {
    // Initialize FFI for SQLite Desktop/Test Support
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('OfflineSyncService Local Retrieval Tests', () {
    late OfflineSyncService syncService;
    late String dbPath;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      syncService = OfflineSyncService();

      // Ensure a fresh database for each test
      dbPath = p.join(await getDatabasesPath(), 'tra_fpcl_offline.db');
      await databaseFactory.deleteDatabase(dbPath);

      // Explicitly close prior connections inside the singleton
      await syncService.close();

      // Initialize the service and construct SQLite tables
      await syncService.init();
    });

    tearDown(() async {
      await syncService.close();
      await databaseFactory.deleteDatabase(dbPath);
    });

    test('getLocalProfile returns correct profile explicitly when cached locally', () async {
      final db = await databaseFactory.openDatabase(dbPath);

      await db.insert('profiles', {
        'uid': 'test-uid-1',
        'name': 'Farmer John',
        'phone': '1234567890',
        'role': 'farmer',
        'email': 'john@example.com',
        'district': 'Hyderabad',
        'synced_at': DateTime.now().toIso8601String(),
      });

      final profile = await syncService.getLocalProfile('test-uid-1');
      expect(profile, isNotNull);
      expect(profile!['name'], 'Farmer John');
      expect(profile['role'], 'farmer');
    });

    test('getLocalProducts returns populated rows and filters by category', () async {
      final db = await databaseFactory.openDatabase(dbPath);

      await db.insert('products', {
        'id': 'prod-1',
        'name': 'NPK Fertilizer',
        'category': 'Fertilizers',
        'price': 1500.0,
        'unit': 'Bag',
        'stock_quantity': 50,
        'is_active': 1,
        'synced_at': DateTime.now().toIso8601String(),
      });

      await db.insert('products', {
        'id': 'prod-2',
        'name': 'Tomato Seeds',
        'category': 'Seeds',
        'price': 100.0,
        'unit': 'Pack',
        'stock_quantity': 30,
        'is_active': 1,
        'synced_at': DateTime.now().toIso8601String(),
      });

      // Test general retrieval
      final allProducts = await syncService.getLocalProducts();
      expect(allProducts.length, 2);

      // Test categorical retrieval
      final seeds = await syncService.getLocalProducts(category: 'Seeds');
      expect(seeds.length, 1);
      expect(seeds.first['name'], 'Tomato Seeds');
    });

    test('getLocalOrders returns orders cached for the particular user', () async {
      final db = await databaseFactory.openDatabase(dbPath);

      await db.insert('orders', {
        'id': 'order-1',
        'rae_uid': 'test-rae-uid',
        'status': 'pending',
        'total_amount': 2500.0,
        'created_at': DateTime.now().toIso8601String(),
        'synced_at': DateTime.now().toIso8601String(),
      });

      final orders = await syncService.getLocalOrders('test-rae-uid');
      expect(orders.length, 1);
      expect(orders.first['id'], 'order-1');
      expect(orders.first['status'], 'pending');

      final unknownOrders = await syncService.getLocalOrders('unknown-uid');
      expect(unknownOrders.isEmpty, isTrue);
    });

    test('getLocalNotifications returns accurate subset', () async {
      final db = await databaseFactory.openDatabase(dbPath);

      await db.insert('notifications', {
        'id': 'notif-1',
        'uid': 'test-user',
        'title': 'New Order Received',
        'body': 'Check your dashboard',
        'is_read': 0,
        'created_at': DateTime.now().toIso8601String(),
        'synced_at': DateTime.now().toIso8601String(),
      });

      final notifications = await syncService.getLocalNotifications('test-user');
      expect(notifications.length, 1);
      expect(notifications.first['title'], 'New Order Received');
      expect(notifications.first['is_read'], 0);
    });
  });
}
