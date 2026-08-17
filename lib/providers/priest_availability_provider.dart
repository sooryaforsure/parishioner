import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PriestAvailabilityProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;
  
  List<PriestInfo> _priests = [];
  List<PriestEvent> _allEvents = [];
  Map<DateTime, List<PriestEvent>> _eventsByDate = {};
  bool _isLoading = false;
  String? _error;
  String? _churchId;

  List<PriestInfo> get priests => _priests;
  List<PriestEvent> get allEvents => _allEvents;
  Map<DateTime, List<PriestEvent>> get eventsByDate => _eventsByDate;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get churchId => _churchId;

  // Fetch priests assigned to user's church and their events
  Future<void> fetchPriestAvailability() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      // 1. Get parishioner's church
      final parishionerData = await _supabase
          .from('parishioners')
          .select('church_id')
          .eq('user_id', userId)
          .single();

      _churchId = parishionerData['church_id'];

      if (_churchId == null) {
        throw Exception('Church not assigned to your profile');
      }

      // 2. Fetch priests assigned to this church
      final priestsData = await _supabase
          .from('church_priests')
          .select('''
            priests:priest_id (
              id,
              name,
              email,
              dob,
              ordination_date,
              feast_date,
              motto,
              is_active
            )
          ''')
          .eq('church_id', _churchId!);

      _priests = (priestsData as List)
          .map((item) => PriestInfo.fromJson(item['priests']))
          .where((priest) => priest.isActive)
          .toList();

      // 3. Fetch all events for these priests
      if (_priests.isNotEmpty) {
        final priestIds = _priests.map((p) => p.id).toList();
        
        final eventsData = await _supabase
            .from('events')
            .select('''
              *,
              priests:priest_id (
                id,
                name
              )
            ''')
            .inFilter('priest_id', priestIds)
            .gte('event_date', DateTime.now().toIso8601String())
            .order('event_date', ascending: true)
            .order('start_time', ascending: true);

        _allEvents = (eventsData as List)
            .map((e) => PriestEvent.fromJson(e))
            .toList();

        // Group events by date
        _eventsByDate = {};
        for (var event in _allEvents) {
          final dateKey = DateTime(
            event.eventDate.year,
            event.eventDate.month,
            event.eventDate.day,
          );
          
          if (_eventsByDate.containsKey(dateKey)) {
            _eventsByDate[dateKey]!.add(event);
          } else {
            _eventsByDate[dateKey] = [event];
          }
        }
      }

      _isLoading = false;
      notifyListeners();
    } catch (e) {
      print('❌ Error fetching priest availability: $e');
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  // Get availability status for a specific date
  AvailabilityStatus getAvailabilityForDate(DateTime date) {
    final dateKey = DateTime(date.year, date.month, date.day);
    final events = _eventsByDate[dateKey] ?? [];
    
    if (events.isEmpty) {
      return AvailabilityStatus.available;
    }
    
    // If there are events covering most of the day (more than 4 hours total)
    int totalMinutes = 0;
    for (var event in events) {
      totalMinutes += _calculateEventDuration(event);
    }
    
    if (totalMinutes >= 240) { // 4 hours or more
      return AvailabilityStatus.busy;
    } else {
      return AvailabilityStatus.partiallyAvailable;
    }
  }

  // Get events for a specific date
  List<PriestEvent> getEventsForDate(DateTime date) {
    final dateKey = DateTime(date.year, date.month, date.day);
    return _eventsByDate[dateKey] ?? [];
  }

  // Calculate event duration in minutes
  int _calculateEventDuration(PriestEvent event) {
    final start = _parseTime(event.startTime);
    final end = _parseTime(event.endTime);
    
    return end.difference(start).inMinutes;
  }

  DateTime _parseTime(String time) {
    final parts = time.split(':');
    final now = DateTime.now();
    return DateTime(
      now.year,
      now.month,
      now.day,
      int.parse(parts[0]),
      int.parse(parts[1]),
    );
  }

  // Check if a specific time slot is available
  bool isTimeSlotAvailable(DateTime date, String time) {
    final events = getEventsForDate(date);
    final checkTime = _parseTime(time);
    
    for (var event in events) {
      final start = _parseTime(event.startTime);
      final end = _parseTime(event.endTime);
      
      if (checkTime.isAfter(start) && checkTime.isBefore(end)) {
        return false;
      }
    }
    
    return true;
  }
}

// Priest Info Model
class PriestInfo {
  final String id;
  final String name;
  final String email;
  final DateTime? dateOfBirth;
  final DateTime? ordinationDate;
  final DateTime? feastDate;
  final String? motto;
  final bool isActive;

  PriestInfo({
    required this.id,
    required this.name,
    required this.email,
    this.dateOfBirth,
    this.ordinationDate,
    this.feastDate,
    this.motto,
    required this.isActive,
  });

  factory PriestInfo.fromJson(Map<String, dynamic> json) {
    return PriestInfo(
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
    );
  }
}

// Priest Event Model
class PriestEvent {
  final String id;
  final String priestId;
  final String priestName;
  final String title;
  final String? description;
  final bool isPublic;
  final DateTime eventDate;
  final String startTime;
  final String endTime;
  final String status;

  PriestEvent({
    required this.id,
    required this.priestId,
    required this.priestName,
    required this.title,
    this.description,
    required this.isPublic,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
    required this.status,
  });

  factory PriestEvent.fromJson(Map<String, dynamic> json) {
    return PriestEvent(
      id: json['id'],
      priestId: json['priest_id'],
      priestName: json['priests']?['name'] ?? 'Unknown',
      title: json['title'],
      description: json['description'],
      isPublic: json['is_public'] ?? false,
      eventDate: DateTime.parse(json['event_date']),
      startTime: json['start_time'],
      endTime: json['end_time'],
      status: json['status'] ?? 'scheduled',
    );
  }

  // Get display title (hide if not public)
  String get displayTitle {
    return isPublic ? title : 'Busy';
  }

  // Get display description (hide if not public)
  String? get displayDescription {
    return isPublic ? description : null;
  }
}

// Availability Status Enum
enum AvailabilityStatus {
  available,      // Green - No events
  partiallyAvailable, // Yellow - Some events but still available
  busy,          // Orange - Mostly occupied
}
