import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth/auth_gate.dart';

class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({Key? key}) : super(key: key);

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  final _houseNameController = TextEditingController();
  final _addressController = TextEditingController();

  String? _selectedChurchId;
  String? _selectedForaneId;
  List<Map<String, dynamic>> _churches = [];
  List<Map<String, dynamic>> _foranes = [];

  bool _isLoading = false;
  bool _isLoadingData = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _houseNameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      // Load foranes
      final foraneResponse = await _supabase
          .from('foranes')
          .select('id, name')
          .order('name');

      setState(() {
        _foranes = List<Map<String, dynamic>>.from(foraneResponse);
        _isLoadingData = false;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
      setState(() => _isLoadingData = false);
    }
  }

  Future<void> _loadChurches(String foraneId) async {
    try {
      final churchResponse = await _supabase
          .from('churches')
          .select('id, name')
          .eq('forane_id', foraneId)
          .order('name');

      setState(() {
        _churches = List<Map<String, dynamic>>.from(churchResponse);
        _selectedChurchId = null; // Reset church selection when forane changes
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading churches: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userId = _supabase.auth.currentUser?.id;

      if (userId == null) {
        throw Exception('User not authenticated');
      }

      print('🔵 Updating parishioner profile...');

      // Update parishioner record
      await _supabase.from('parishioners').update({
        'house_name': _houseNameController.text.trim(),
        'address': _addressController.text.trim(),
        'church_id': _selectedChurchId,
        'forane_id': _selectedForaneId,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('user_id', userId);

      print('✅ Profile updated successfully');

      if (mounted) {
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile setup completed!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        // Wait a moment for the snackbar to show
        await Future.delayed(const Duration(milliseconds: 500));

        // Force navigation by reloading auth state
        // This will trigger AuthGate to re-evaluate and navigate to HomeScreen
        print('🔄 Refreshing auth state...');
        await _supabase.auth.refreshSession();

        // If still mounted, force a rebuild by popping all routes and letting AuthGate handle it
        if (mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (context) => const AuthGate()),
                (route) => false,
          );
        }
      }
    } catch (e) {
      print('❌ Error updating profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingData) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Icon(
                  Icons.person_outline,
                  size: 60,
                  color: Theme.of(context).primaryColor,
                ),
                const SizedBox(height: 16),
                Text(
                  'Welcome!',
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Please complete your profile to continue',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),

                // Forane Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedForaneId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Forane',
                    hintText: 'Select your forane',
                    prefixIcon: Icon(Icons.location_city),
                  ),
                  items: _foranes.map((forane) {
                    return DropdownMenuItem<String>(
                      value: forane['id'],
                      child: Text(
                        forane['name'],
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedForaneId = value;
                      _churches = [];
                      _selectedChurchId = null;
                    });
                    if (value != null) {
                      _loadChurches(value);
                    }
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please select your forane';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Church Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedChurchId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Church',
                    hintText: 'Select your church',
                    prefixIcon: Icon(Icons.church),
                  ),
                  items: _churches.map((church) {
                    return DropdownMenuItem<String>(
                      value: church['id'],
                      child: Text(
                        church['name'],
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: _selectedForaneId == null
                      ? null
                      : (value) {
                    setState(() {
                      _selectedChurchId = value;
                    });
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please select your church';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // House Name Field
                TextFormField(
                  controller: _houseNameController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'House Name',
                    hintText: 'Enter your house name',
                    prefixIcon: Icon(Icons.home_outlined),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your house name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Address Field
                TextFormField(
                  controller: _addressController,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    hintText: 'Enter your full address',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Please enter your address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                // Submit Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _handleSubmit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : const Text(
                    'Complete Setup',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}