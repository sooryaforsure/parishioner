import 'package:flutter/material.dart';
import 'package:parishioners_app/booking_service_screen.dart';
import 'package:parishioners_app/priest_availability_screen.dart';
import 'package:parishioners_app/search_directory_screen.dart';
import 'package:parishioners_app/service_booking_screen_full.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth/auth_service.dart';
import 'complaints_screen.dart';
import 'eventCalenderScreen.dart';
import 'parishioner_notifications_screen.dart';
import 'user_settings_screen.dart';
import 'faq_screen.dart';


class HomeScreen extends StatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 2; // Start with Booking/Service (middle tab)
  int _unreadCount = 0;

  final List<Widget> _screens = [
    const EventsScreen(),
    const PriestAvailabilityScreen(),
    const BookingServiceScreen(),
    const ComplaintsScreen(),
    const SearchDirectoryScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _fetchUnreadCount();
  }

  Future<void> _fetchUnreadCount() async {
    try {
      final supabase = Supabase.instance.client;
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      // Get parishioner record
      final parishData = await supabase
          .from('parishioners')
          .select('id, church_id')
          .eq('user_id', userId)
          .single();

      final parishionerId = parishData['id'] as String;
      final churchId = parishData['church_id'] as String;

      // All notification IDs for this church
      final allNotifs = await supabase
          .from('parishioner_notifications')
          .select('id')
          .eq('church_id', churchId);

      // Read notification IDs for this parishioner
      final readNotifs = await supabase
          .from('parishioner_notification_reads')
          .select('notification_id')
          .eq('parishioner_id', parishionerId);

      final readIds =
          (readNotifs as List).map((r) => r['notification_id']).toSet();
      final total = (allNotifs as List).length;
      final unread = total - readIds.length;

      if (mounted) {
        setState(() => _unreadCount = unread < 0 ? 0 : unread);
      }
    } catch (e) {
      debugPrint('Error fetching unread count: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('myParish'),
        actions: [
          // Notifications Bell with unread badge
          IconButton(
            icon: Badge(
              isLabelVisible: _unreadCount > 0,
              label: _unreadCount > 99
                  ? const Text('99+')
                  : Text('$_unreadCount'),
              backgroundColor: Colors.red,
              textColor: Colors.white,
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) =>
                      const ParishionerNotificationsScreen(),
                ),
              ).then((_) => _fetchUnreadCount());
            },
          ),
          // Menu
          PopupMenuButton<String>(
            icon: const Icon(Icons.menu),
            onSelected: (value) async {
              if (value == 'faq') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const FaqScreen()),
                );
              } else if (value == 'settings') {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const UserSettingsScreen(),
                  ),
                );
              } else if (value == 'logout') {
                _handleLogout();
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'faq',
                child: Row(
                  children: [
                    Icon(Icons.help_outline),
                    SizedBox(width: 12),
                    Text('FAQ'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: Row(
                  children: [
                    Icon(Icons.person_outline),
                    SizedBox(width: 12),
                    Text('Edit Profile'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 12),
                    Text('Logout', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: _screens[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).primaryColor,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.event),
            label: 'Events',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_outline),
            label: 'Priest',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.book_online),
            label: 'Booking',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.comment_outlined),
            label: 'Complaints',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search),
            label: 'Search',
          ),
        ],
      ),
    );
  }

  Future<void> _handleLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );

    if (shouldLogout == true) {
      await AuthService().signOut();
    }
  }
}



