import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ComplaintsProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;

  List<Complaint> _myComplaints = [];
  List<ComplaintNotification> _notifications = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _error;

  List<Complaint> get myComplaints => _myComplaints;
  List<ComplaintNotification> get notifications => _notifications;
  int get unreadNotifications =>
      _notifications.where((n) => !n.isRead).length;
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get error => _error;

  // Fetch parishioner's own complaints
  Future<void> fetchMyComplaints() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final parishioner = await _supabase
          .from('parishioners')
          .select('id')
          .eq('user_id', userId)
          .single();

      final data = await _supabase
          .from('complaints')
          .select('''
            *,
            churches:church_id (id, name),
            priests:priest_id (id, name)
          ''')
          .eq('parishioner_id', parishioner['id'])
          .order('created_at', ascending: false);

      _myComplaints = (data as List).map((e) => Complaint.fromJson(e)).toList();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  // Fetch acknowledgment notifications
  Future<void> fetchNotifications() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return;

      final parishioner = await _supabase
          .from('parishioners')
          .select('id')
          .eq('user_id', userId)
          .single();

      final data = await _supabase
          .from('complaint_notifications')
          .select('*, complaints:complaint_id (subject)')
          .eq('parishioner_id', parishioner['id'])
          .order('created_at', ascending: false);

      _notifications =
          (data as List).map((e) => ComplaintNotification.fromJson(e)).toList();
      notifyListeners();
    } catch (e) {
      print('Error fetching notifications: $e');
    }
  }

  // Submit a new complaint
  Future<void> submitComplaint({
    required String category,
    required String subject,
    required String description,
    String? churchId,
    String? priestId,
    required bool isAnonymous,
  }) async {
    _isSubmitting = true;
    _error = null;
    notifyListeners();

    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final parishioner = await _supabase
          .from('parishioners')
          .select('id')
          .eq('user_id', userId)
          .single();

      await _supabase.from('complaints').insert({
        'parishioner_id': parishioner['id'],
        'church_id': churchId,
        'priest_id': priestId,
        'category': category,
        'subject': subject,
        'description': description,
        'is_anonymous': isAnonymous,
        'status': 'pending',
      });

      await fetchMyComplaints();
      _isSubmitting = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isSubmitting = false;
      notifyListeners();
      rethrow;
    }
  }

  // Mark notification as read
  Future<void> markNotificationRead(String notificationId) async {
    try {
      await _supabase
          .from('complaint_notifications')
          .update({'is_read': true})
          .eq('id', notificationId);

      final idx = _notifications.indexWhere((n) => n.id == notificationId);
      if (idx != -1) {
        _notifications[idx] = _notifications[idx].copyWith(isRead: true);
        notifyListeners();
      }
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }
}

// Models
class Complaint {
  final String id;
  final String? parishionerId;
  final String? churchId;
  final String? churchName;
  final String? priestId;
  final String? priestName;
  final String category;
  final String subject;
  final String description;
  final bool isAnonymous;
  final String status;
  final bool isAcknowledged;
  final DateTime? acknowledgedAt;
  final DateTime createdAt;

  Complaint({
    required this.id,
    this.parishionerId,
    this.churchId,
    this.churchName,
    this.priestId,
    this.priestName,
    required this.category,
    required this.subject,
    required this.description,
    required this.isAnonymous,
    required this.status,
    required this.isAcknowledged,
    this.acknowledgedAt,
    required this.createdAt,
  });

  factory Complaint.fromJson(Map<String, dynamic> json) {
    return Complaint(
      id: json['id'],
      parishionerId: json['parishioner_id'],
      churchId: json['church_id'],
      churchName: json['churches']?['name'],
      priestId: json['priest_id'],
      priestName: json['priests']?['name'],
      category: json['category'],
      subject: json['subject'],
      description: json['description'],
      isAnonymous: json['is_anonymous'] ?? false,
      status: json['status'] ?? 'pending',
      isAcknowledged: json['is_acknowledged'] ?? false,
      acknowledgedAt: json['acknowledged_at'] != null
          ? DateTime.parse(json['acknowledged_at'])
          : null,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class ComplaintNotification {
  final String id;
  final String complaintId;
  final String? complaintSubject;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  ComplaintNotification({
    required this.id,
    required this.complaintId,
    this.complaintSubject,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  factory ComplaintNotification.fromJson(Map<String, dynamic> json) {
    return ComplaintNotification(
      id: json['id'],
      complaintId: json['complaint_id'],
      complaintSubject: json['complaints']?['subject'],
      message: json['message'],
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  ComplaintNotification copyWith({bool? isRead}) {
    return ComplaintNotification(
      id: id,
      complaintId: complaintId,
      complaintSubject: complaintSubject,
      message: message,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
