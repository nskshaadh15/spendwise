import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> testSupabaseConnection() async {
  try {
    final response = await Supabase.instance.client
        .from('transactions')
        .select()
        .limit(1);

    debugPrint('Supabase connection successful!');
    debugPrint('Response: $response');
  } catch (error, stackTrace) {
    debugPrint('Supabase connection failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }
}
