import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/env.dart';
import 'core/settings/app_settings.dart';

Future<void> main() async {
  // Web addresses without the '#' (e.g. /home instead of /#/home). Does nothing on phones.
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();

  // No keys: show how to fix it instead of crashing on start-up.
  if (Env.supabaseUrl.isEmpty ||
      Env.supabaseAnonKey.isEmpty ||
      Env.supabaseAnonKey.startsWith('PASTE')) {
    runApp(const _MissingConfigApp());
    return;
  }

  final prefs = await SharedPreferences.getInstance();
  await Supabase.initialize(url: Env.supabaseUrl, anonKey: Env.supabaseAnonKey);
  runApp(ProviderScope(
    overrides: [sharedPrefsProvider.overrideWithValue(prefs)],
    child: const LUnityApp(),
  ));
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Supabase keys are missing.\n\n'
              '1. Open app/lib/core/supabase_keys.dart\n'
              '2. Paste the anon public key from Supabase > Project Settings > API Keys\n'
              '3. Save and run the app again',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
