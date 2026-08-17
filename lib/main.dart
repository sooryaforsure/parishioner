import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:parishioners_app/providers/complaints_provider.dart';
import 'package:parishioners_app/providers/priest_availability_provider.dart';
import 'package:parishioners_app/providers/search_directory_provider.dart';
import 'package:parishioners_app/providers/services_provider.dart';
import 'package:provider/provider.dart' as provider;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/auth_gate.dart';
import 'app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(
    fileName: ".env",
  ); // Load environment variables from .env file
  // Initialize Supabase
  await Supabase.initialize(
    url: dotenv.env['SUPABASE_URL']!,
    anonKey: dotenv.env['SUPABASE_ANON_KEY']!,
  );

  runApp(
    ProviderScope(
      child: provider.MultiProvider(
        providers: [
          provider.ChangeNotifierProvider(create: (_) => ComplaintsProvider()),
          provider.ChangeNotifierProvider(create: (_) => ServicesProvider()),
          provider.ChangeNotifierProvider(
            create: (_) => PriestAvailabilityProvider(),
          ),
          provider.ChangeNotifierProvider(
            create: (_) => SearchDirectoryProvider(),
          ),
        ],
        child: const ParishionersApp(),
      ),
    ),
  );
}

class ParishionersApp extends StatelessWidget {
  const ParishionersApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Parishioners App',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      home: const AuthGate(),
    );
  }
}
