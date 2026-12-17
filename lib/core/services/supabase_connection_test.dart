import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';


class SupabaseConnectionTest {
  static Future<bool> test() async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;

      if (user == null) {
        debugPrint('TEST FAILED: No authenticated user.');
        return false;
      }

      final response = await client.from('transactions').select('id').limit(1);

      debugPrint('================================');
      debugPrint('SUPABASE CONNECTION SUCCESS');
      debugPrint('Authenticated user: ${user.id}');
      debugPrint('Records returned: ${response.length}');
      debugPrint('================================');

      return true;
    } catch (error, stackTrace) {
      debugPrint('SUPABASE CONNECTION FAILED: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  }
}
