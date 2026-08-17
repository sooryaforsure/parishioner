import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class UserSettingsScreen extends StatefulWidget {
  const UserSettingsScreen({Key? key}) : super(key: key);

  @override
  State<UserSettingsScreen> createState() => _UserSettingsScreenState();
}

class _UserSettingsScreenState extends State<UserSettingsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _supabase = Supabase.instance.client;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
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
    _nameController.dispose();
    _phoneController.dispose();
    _houseNameController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not logged in');

      // Load foranes
      final foraneResponse = await _supabase
          .from('foranes')
          .select('id, name')
          .order('name');
      final foranesList = List<Map<String, dynamic>>.from(foraneResponse);

      // Load parishioner data
      final parishionerResponse = await _supabase
          .from('parishioners')
          .select('name, phone, house_name, address, forane_id, church_id')
          .eq('user_id', userId)
          .maybeSingle();

      if (parishionerResponse == null) {
        throw Exception('Profile not found');
      }

      String? userForaneId = parishionerResponse['forane_id'];
      String? userChurchId = parishionerResponse['church_id'];

      List<Map<String, dynamic>> initialChurches = [];
      if (userForaneId != null) {
        final churchResponse = await _supabase
            .from('churches')
            .select('id, name')
            .eq('forane_id', userForaneId)
            .order('name');
        initialChurches = List<Map<String, dynamic>>.from(churchResponse);
      }

      // Ensure valid selections
      bool foraneExists = foranesList.any((f) => f['id'] == userForaneId);
      if (!foraneExists) {
        userForaneId = null;
        userChurchId = null;
      }
      bool churchExists = initialChurches.any((c) => c['id'] == userChurchId);
      if (!churchExists) {
        userChurchId = null;
      }

      if (mounted) {
        setState(() {
          _foranes = foranesList;
          _churches = initialChurches;
          _nameController.text = parishionerResponse['name'] ?? '';
          _phoneController.text = parishionerResponse['phone'] ?? '';
          _houseNameController.text = parishionerResponse['house_name'] ?? '';
          _addressController.text = parishionerResponse['address'] ?? '';
          _selectedForaneId = userForaneId;
          _selectedChurchId = userChurchId;
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading data: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoadingData = false);
      }
    }
  }

  Future<void> _loadChurches(String foraneId) async {
    try {
      final churchResponse = await _supabase
          .from('churches')
          .select('id, name')
          .eq('forane_id', foraneId)
          .order('name');

      if (mounted) {
        setState(() {
          _churches = List<Map<String, dynamic>>.from(churchResponse);
          _selectedChurchId = null;
        });
      }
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

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      await _supabase.from('parishioners').update({
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'house_name': _houseNameController.text.trim(),
        'address': _addressController.text.trim(),
        'church_id': _selectedChurchId,
        'forane_id': _selectedForaneId,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('user_id', userId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context); // Return to previous screen
      }
    } catch (e) {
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
      return Scaffold(
        appBar: AppBar(title: const Text('Profile Settings')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile Settings'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Name Field
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Full Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please enter your name' : null,
                ),
                const SizedBox(height: 16),
                
                // Phone Field
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Phone Number',
                    prefixIcon: Icon(Icons.phone_outlined),
                  ),
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please enter your phone number' : null,
                ),
                const SizedBox(height: 16),

                // Forane Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedForaneId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Forane',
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
                    if (value != null && value != _selectedForaneId) {
                      setState(() {
                        _selectedForaneId = value;
                        _churches = []; // clear churches till new ones load
                        _selectedChurchId = null;
                      });
                      _loadChurches(value);
                    }
                  },
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please select your forane' : null,
                ),
                const SizedBox(height: 16),

                // Church Dropdown
                DropdownButtonFormField<String>(
                  value: _selectedChurchId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Church',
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
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please select your church' : null,
                ),
                const SizedBox(height: 16),

                // House Name Field
                TextFormField(
                  controller: _houseNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'House Name',
                    prefixIcon: Icon(Icons.home_outlined),
                  ),
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please enter your house name' : null,
                ),
                const SizedBox(height: 16),

                // Address Field
                TextFormField(
                  controller: _addressController,
                  textCapitalization: TextCapitalization.words,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Address',
                    prefixIcon: Icon(Icons.location_on_outlined),
                    alignLabelWithHint: true,
                  ),
                  validator: (value) => 
                    (value == null || value.isEmpty) ? 'Please enter your address' : null,
                ),
                const SizedBox(height: 32),

                // Save Button
                ElevatedButton(
                  onPressed: _isLoading ? null : _handleSave,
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
                          'Save Changes',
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
