import 'package:flutter/widgets.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tra_fpcl_app/services/admin_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: 'YOUR_URL', // How to initialize? 
    anonKey: 'YOUR_KEY',
  );

  final adminService = AdminService();
  final stats = await adminService.getStats();
  print('Stats pending: ${stats.pendingOrders}');

  final pendingOrders = await adminService.getPendingOrders(limit: 5);
  print('Pending orders length: ${pendingOrders.length}');
}
