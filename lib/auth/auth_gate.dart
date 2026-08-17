import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../home_screen.dart';
import '../login_screen.dart';
import '../profile_setup_screen.dart';
import 'auth_service.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: Supabase.instance.client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LoadingScreen();
        }

        final session = snapshot.hasData ? snapshot.data!.session : null;

        // If no session, show login
        if (session == null) {
          return const LoginScreen();
        }

        // If session exists, verify user role and profile completion
        return FutureBuilder<Map<String, dynamic>>(
          future: _verifyUserAccess(session.user.id),
          builder: (context, verifySnapshot) {
            if (verifySnapshot.connectionState == ConnectionState.waiting) {
              return const LoadingScreen();
            }

            if (verifySnapshot.hasError) {
              return ErrorScreen(
                message: 'Error loading user data: ${verifySnapshot.error}',
              );
            }

            final data = verifySnapshot.data;

            // Check if user has parishioner role
            if (data?['role'] != 'parishioner') {
              return const UnauthorizedScreen();
            }

            // Check if profile is complete
            if (data?['profileComplete'] != true) {
              return const ProfileSetupScreen();
            }

            // All checks passed, go to home
            return const HomeScreen();
          },
        );
      },
    );
  }

  Future<Map<String, dynamic>> _verifyUserAccess(String userId) async {
    final authService = AuthService();

    try {
      // Get user role from user_profiles
      String? role = await authService.getUserRole(userId);
      print('🔍 User role from database: $role');

      // If role is not 'parishioner', check if a parishioners record exists.
      // This handles the race condition where the database trigger hasn't
      // updated user_profiles.role yet, but the app code has already
      // created the parishioner record.
      if (role != 'parishioner') {
        final parishioner = await authService.getParishioner(userId);
        if (parishioner != null) {
          print('🔍 Parishioner record found — treating as parishioner despite role=$role');
          role = 'parishioner';
        }
      }

      // Check if profile is complete
      final profileComplete = await authService.isProfileComplete(userId);
      print('🔍 Profile complete: $profileComplete');

      return {
        'role': role,
        'profileComplete': profileComplete,
      };
    } catch (e) {
      print('❌ Error verifying user access: $e');
      rethrow;
    }
  }
}

// Loading Screen
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}

// Unauthorized Screen
class UnauthorizedScreen extends StatelessWidget {
  const UnauthorizedScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.block,
                size: 80,
                color: Colors.red,
              ),
              const SizedBox(height: 24),
              const Text(
                'Access Denied',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'This app is only for parishioners. Please use the appropriate app for your role.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () async {
                  await AuthService().signOut();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Error Screen
class ErrorScreen extends StatelessWidget {
  final String message;

  const ErrorScreen({
    Key? key,
    required this.message,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 80,
                color: Colors.orange,
              ),
              const SizedBox(height: 24),
              const Text(
                'Oops! Something went wrong',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () async {
                  await AuthService().signOut();
                },
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}