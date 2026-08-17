import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SearchDirectoryProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;
  
  List<Church> _churches = [];
  List<Church> _filteredChurches = [];
  List<Priest> _priests = [];
  List<Priest> _filteredPriests = [];
  List<Forane> _foranes = [];
  
  bool _isLoadingChurches = false;
  bool _isLoadingPriests = false;
  String? _error;

  List<Church> get churches => _filteredChurches;
  List<Priest> get priests => _filteredPriests;
  List<Forane> get foranes => _foranes;
  bool get isLoadingChurches => _isLoadingChurches;
  bool get isLoadingPriests => _isLoadingPriests;
  String? get error => _error;

  // Fetch all churches
  Future<void> fetchChurches() async {
    _isLoadingChurches = true;
    _error = null;
    notifyListeners();

    try {
      final data = await _supabase
          .from('churches')
          .select('''
            *,
            foranes:forane_id (
              id,
              name
            )
          ''')
          .order('name', ascending: true);

      _churches = (data as List).map((e) => Church.fromJson(e)).toList();
      _filteredChurches = _churches;
      
      _isLoadingChurches = false;
      notifyListeners();
    } catch (e) {
      print('❌ Error fetching churches: $e');
      _error = e.toString();
      _isLoadingChurches = false;
      notifyListeners();
      rethrow;
    }
  }

  // Fetch all priests
  Future<void> fetchPriests() async {
    _isLoadingPriests = true;
    _error = null;
    notifyListeners();

    try {
      final data = await _supabase
          .from('priests')
          .select('''
            id,
            name,
            email,
            dob,
            ordination_date,
            feast_date,
            motto,
            is_active,
            forane_id,
            foranes:forane_id (
              id,
              name
            )
          ''')
          .eq('is_active', true)
          .order('name', ascending: true);

      _priests = (data as List).map((e) => Priest.fromJson(e)).toList();
      _filteredPriests = _priests;
      
      _isLoadingPriests = false;
      notifyListeners();
    } catch (e) {
      print('❌ Error fetching priests: $e');
      _error = e.toString();
      _isLoadingPriests = false;
      notifyListeners();
      rethrow;
    }
  }

  // Fetch foranes for filtering
  Future<void> fetchForanes() async {
    try {
      final data = await _supabase
          .from('foranes')
          .select()
          .order('name', ascending: true);

      _foranes = (data as List).map((e) => Forane.fromJson(e)).toList();
      notifyListeners();
    } catch (e) {
      print('❌ Error fetching foranes: $e');
    }
  }

  // Search churches
  void searchChurches(String query) {
    if (query.isEmpty) {
      _filteredChurches = _churches;
    } else {
      _filteredChurches = _churches.where((church) {
        final searchLower = query.toLowerCase();
        return church.name.toLowerCase().contains(searchLower) ||
               (church.foraneName?.toLowerCase().contains(searchLower) ?? false) ||
               (church.description?.toLowerCase().contains(searchLower) ?? false);
      }).toList();
    }
    notifyListeners();
  }

  // Search priests
  void searchPriests(String query) {
    if (query.isEmpty) {
      _filteredPriests = _priests;
    } else {
      _filteredPriests = _priests.where((priest) {
        final searchLower = query.toLowerCase();
        return priest.name.toLowerCase().contains(searchLower) ||
               (priest.foraneName?.toLowerCase().contains(searchLower) ?? false) ||
               (priest.motto?.toLowerCase().contains(searchLower) ?? false);
      }).toList();
    }
    notifyListeners();
  }

  // Filter churches by forane
  void filterChurchesByForane(String? foraneId) {
    if (foraneId == null || foraneId.isEmpty) {
      _filteredChurches = _churches;
    } else {
      _filteredChurches = _churches.where((church) {
        return church.foraneId == foraneId;
      }).toList();
    }
    notifyListeners();
  }

  // Filter priests by forane
  void filterPriestsByForane(String? foraneId) {
    if (foraneId == null || foraneId.isEmpty) {
      _filteredPriests = _priests;
    } else {
      _filteredPriests = _priests.where((priest) {
        return priest.foraneId == foraneId;
      }).toList();
    }
    notifyListeners();
  }

  // Clear all filters
  void clearFilters() {
    _filteredChurches = _churches;
    _filteredPriests = _priests;
    notifyListeners();
  }
}

// Church Model
class Church {
  final String id;
  final String name;
  final String? description;
  final String? foraneId;
  final String? foraneName;
  final String? phone;
  final String? email;
  final String? mapLink;

  Church({
    required this.id,
    required this.name,
    this.description,
    this.foraneId,
    this.foraneName,
    this.phone,
    this.email,
    this.mapLink,
  });

  factory Church.fromJson(Map<String, dynamic> json) {
    return Church(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      foraneId: json['forane_id'],
      foraneName: json['foranes']?['name'] ?? json['forane_name'],
      phone: json['phone'],
      email: json['email'],
      mapLink: json['map_link'],
    );
  }
}

// Priest Model (without phone number)
class Priest {
  final String id;
  final String name;
  final String email;
  final DateTime? dateOfBirth;
  final DateTime? ordinationDate;
  final DateTime? feastDate;
  final String? motto;
  final bool isActive;
  final String? foraneId;
  final String? foraneName;

  Priest({
    required this.id,
    required this.name,
    required this.email,
    this.dateOfBirth,
    this.ordinationDate,
    this.feastDate,
    this.motto,
    required this.isActive,
    this.foraneId,
    this.foraneName,
  });

  factory Priest.fromJson(Map<String, dynamic> json) {
    return Priest(
      id: json['id'],
      name: json['name'],
      email: json['email'],
      dateOfBirth: json['dob'] != null ? DateTime.parse(json['dob']) : null,
      ordinationDate: json['ordination_date'] != null 
          ? DateTime.parse(json['ordination_date']) 
          : null,
      feastDate: json['feast_date'] != null 
          ? DateTime.parse(json['feast_date']) 
          : null,
      motto: json['motto'],
      isActive: json['is_active'] ?? true,
      foraneId: json['forane_id'],
      foraneName: json['foranes']?['name'],
    );
  }

  // Calculate age
  int? get age {
    if (dateOfBirth == null) return null;
    final today = DateTime.now();
    int age = today.year - dateOfBirth!.year;
    if (today.month < dateOfBirth!.month || 
        (today.month == dateOfBirth!.month && today.day < dateOfBirth!.day)) {
      age--;
    }
    return age;
  }

  // Calculate years since ordination
  int? get yearsSinceOrdination {
    if (ordinationDate == null) return null;
    final today = DateTime.now();
    return today.year - ordinationDate!.year;
  }
}

// Forane Model
class Forane {
  final String id;
  final String name;

  Forane({
    required this.id,
    required this.name,
  });

  factory Forane.fromJson(Map<String, dynamic> json) {
    return Forane(
      id: json['id'],
      name: json['name'],
    );
  }
}
