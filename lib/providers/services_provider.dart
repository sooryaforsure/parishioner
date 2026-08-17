import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ServicesProvider with ChangeNotifier {
  final _supabase = Supabase.instance.client;

  List<Service> _services = [];
  List<Booking> _myBookings = [];
  bool _isLoading = false;
  String? _error;

  List<Service> get services => _services;
  List<Booking> get myBookings => _myBookings;
  bool get isLoading => _isLoading;
  String? get error => _error;

  // Fetch all available services
  Future<void> fetchServices() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final data = await _supabase
          .from('services')
          .select()
          .eq('is_online_booking', true)
          .order('title', ascending: true);

      _services = (data as List).map((e) => Service.fromJson(e)).toList();
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  // Fetch user's bookings
  Future<void> fetchMyBookings() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return;

      // Get parishioner's phone
      final parishionerData = await _supabase
          .from('parishioners')
          .select('phone')
          .eq('user_id', userId)
          .single();

      final phone = parishionerData['phone'];

      // Fetch bookings by phone number
      final data = await _supabase
          .from('bookings')
          .select('''
            *,
            services:service_id (
              id,
              title,
              total_amount
            ),
            churches:church_id (
              id,
              name
            )
          ''')
          .eq('customer_phone', phone)
          .order('created_at', ascending: false);

      _myBookings = (data as List).map((e) => Booking.fromJson(e)).toList();
      notifyListeners();
    } catch (e) {
      print('Error fetching bookings: $e');
      rethrow;
    }
  }

  // Create a new booking
  Future<String> createBooking({
    required String serviceId,
    required String churchId,
    required String customerName,
    required String customerHouseName,
    required String customerPhone,
    required int quantity,
    required double totalAmount,
    required String paymentMode, // Always 'gpay' for parishioners
    String? paymentReference,
    String? notes,
  }) async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('User not authenticated');

      final bookingData = {
        'service_id': serviceId,
        'church_id': churchId,
        'booked_by_admin_id': userId,
        'customer_name': customerName,
        'customer_house_name': customerHouseName,
        'customer_phone': customerPhone,
        'quantity': quantity,
        'total_amount': totalAmount,
        'payment_mode': paymentMode, // 'gpay' for online payment
        'status': 'confirmed',
        'booking_date': DateTime.now().toIso8601String(),
        'notes': notes,
      };

      final response = await _supabase
          .from('bookings')
          .insert(bookingData)
          .select()
          .single();

      // Always create transaction record for online payments
      if (paymentReference != null) {
        await _supabase.from('transactions').insert({
          'booking_id': response['id'],
          'transaction_type': 'payment',
          'amount': totalAmount,
          'payment_method': 'razorpay',
          'payment_reference': paymentReference,
          'created_by': userId,
        });
      }

      await fetchMyBookings(); // Refresh bookings
      return response['id'];
    } catch (e) {
      print('Error creating booking: $e');
      rethrow;
    }
  }
}

// Service Model
class Service {
  final String id;
  final String title;
  final double totalAmount;
  final bool isOnlineBooking;
  final double priestAmount;
  final double kapyarAmount;
  final double altarBoysAmount;
  final double choirAmount;
  final double churchAmount;

  Service({
    required this.id,
    required this.title,
    required this.totalAmount,
    required this.isOnlineBooking,
    required this.priestAmount,
    required this.kapyarAmount,
    required this.altarBoysAmount,
    required this.choirAmount,
    required this.churchAmount,
  });

  factory Service.fromJson(Map<String, dynamic> json) {
    return Service(
      id: json['id'],
      title: json['title'],
      totalAmount: (json['total_amount'] as num).toDouble(),
      isOnlineBooking: json['is_online_booking'] ?? true,
      priestAmount: (json['priest_amount'] as num).toDouble(),
      kapyarAmount: (json['kapyar_amount'] as num).toDouble(),
      altarBoysAmount: (json['altar_boys_amount'] as num).toDouble(),
      choirAmount: (json['choir_amount'] as num).toDouble(),
      churchAmount: (json['church_amount'] as num).toDouble(),
    );
  }
}

// Booking Model
class Booking {
  final String id;
  final String serviceId;
  final String serviceName;
  final String churchId;
  final String churchName;
  final String customerName;
  final String customerHouseName;
  final String customerPhone;
  final int quantity;
  final double totalAmount;
  final String paymentMode;
  final String status;
  final DateTime bookingDate;
  final String? notes;
  final DateTime createdAt;

  Booking({
    required this.id,
    required this.serviceId,
    required this.serviceName,
    required this.churchId,
    required this.churchName,
    required this.customerName,
    required this.customerHouseName,
    required this.customerPhone,
    required this.quantity,
    required this.totalAmount,
    required this.paymentMode,
    required this.status,
    required this.bookingDate,
    this.notes,
    required this.createdAt,
  });

  factory Booking.fromJson(Map<String, dynamic> json) {
    return Booking(
      id: json['id'],
      serviceId: json['service_id'],
      serviceName: json['services']?['title'] ?? 'Unknown Service',
      churchId: json['church_id'],
      churchName: json['churches']?['name'] ?? 'Unknown Church',
      customerName: json['customer_name'],
      customerHouseName: json['customer_house_name'],
      customerPhone: json['customer_phone'],
      quantity: json['quantity'],
      totalAmount: (json['total_amount'] as num).toDouble(),
      paymentMode: json['payment_mode'],
      status: json['status'],
      bookingDate: DateTime.parse(json['booking_date']),
      notes: json['notes'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}