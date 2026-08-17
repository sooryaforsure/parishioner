import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user
  User? get currentUser => _supabase.auth.currentUser;

  // Auth state stream
  Stream<AuthState> get authStateChanges => _supabase.auth.onAuthStateChange;

  // Sign up parishioner
  Future<AuthResponse> signUpParishioner({
    required String email,
    required String password,
    required String name,
    required String phone,
  }) async {
    try {
      print('🔵 Starting registration for: $email');

      // 1. Create auth user
      final authResponse = await _supabase.auth.signUp(
        email: email,
        password: password,
      );

      print('🔵 Auth response: ${authResponse.user?.id}');

      if (authResponse.user != null) {
        try {
          // 2. Try to create or update user profile with parishioner role
          print('🔵 Creating/updating user profile...');

          // First check if profile exists
          final existingProfile = await _supabase
              .from('user_profiles')
              .select()
              .eq('id', authResponse.user!.id)
              .maybeSingle();

          if (existingProfile != null) {
            // Update existing profile
            print('🔵 Profile exists, updating...');
            await _supabase.from('user_profiles').update({
              'role': 'parishioner',
              'mobile_number': phone,
              'is_password_set': true,
            }).eq('id', authResponse.user!.id);
            print('✅ User profile updated');
          } else {
            // Insert new profile
            await _supabase.from('user_profiles').insert({
              'id': authResponse.user!.id,
              'email': email,
              'role': 'parishioner',
              'mobile_number': phone,
              'is_password_set': true,
            });
            print('✅ User profile created');
          }

          // 3. Create parishioner record (minimal data, will complete in profile setup)
          print('🔵 Creating parishioner record...');
          await _supabase.from('parishioners').insert({
            'user_id': authResponse.user!.id,
            'name': name,
            'email': email,
            'phone': phone,
            'is_active': true,
          });
          print('✅ Parishioner record created');
        } catch (e) {
          print('❌ Error creating profile/parishioner: $e');
          // Can't delete user without admin rights, so just throw error
          throw Exception('Failed to complete registration: ${e.toString()}');
        }
      }

      return authResponse;
    } catch (e) {
      print('❌ Registration error: $e');
      rethrow;
    }
  }

  // Sign in
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _supabase.auth.signOut();
    } catch (e) {
      rethrow;
    }
  }

  // Reset password
  Future<void> resetPassword({required String email}) async {
    try {
      await _supabase.auth.resetPasswordForEmail(email);
    } catch (e) {
      rethrow;
    }
  }

  // Update password
  Future<UserResponse> updatePassword({required String newPassword}) async {
    try {
      final response = await _supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );
      return response;
    } catch (e) {
      rethrow;
    }
  }

  // Get user role
  Future<String?> getUserRole(String userId) async {
    try {
      final response = await _supabase
          .from('user_profiles')
          .select('role')
          .eq('id', userId)
          .maybeSingle();

      return response?['role'] as String?;
    } catch (e) {
      rethrow;
    }
  }

  // Check if profile is complete
  Future<bool> isProfileComplete(String userId) async {
    try {
      final response = await _supabase
          .from('parishioners')
          .select('name, church_id, house_name, address')
          .eq('user_id', userId)
          .maybeSingle();

      if (response == null) return false;

      return response['name'] != null &&
          response['church_id'] != null &&
          response['house_name'] != null &&
          response['address'] != null;
    } catch (e) {
      return false;
    }
  }

  // Get parishioner by user ID
  Future<Map<String, dynamic>?> getParishioner(String userId) async {
    try {
      final response = await _supabase
          .from('parishioners')
          .select('*')
          .eq('user_id', userId)
          .maybeSingle();

      return response;
    } catch (e) {
      rethrow;
    }
  }
}