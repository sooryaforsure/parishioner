// faq_screen.dart
import 'package:flutter/material.dart';

class FaqScreen extends StatefulWidget {
  const FaqScreen({Key? key}) : super(key: key);

  @override
  State<FaqScreen> createState() => _FaqScreenState();
}

class _FaqScreenState extends State<FaqScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  int? _expandedIndex;

  static const List<Map<String, String>> _faqs = [
    {
      'category': 'Registration',
      'q': 'How do I register in the app?',
      'a': 'You can register using your email, phone number, and basic details. You must select your forane and church during registration.',
    },
    {
      'category': 'Registration',
      'q': 'I selected the wrong church during registration. What should I do?',
      'a': 'You can change your church directly inside the app. Go to the menu and tap "Edit Profile" to update your forane and church.',
    },
    {
      'category': 'Bookings',
      'q': 'Why can\'t I see some services in my app?',
      'a': 'Only services marked as online booking are visible to users in the app. Contact your church admin if you cannot find a specific service.',
    },
    {
      'category': 'Bookings',
      'q': 'Can I book services without visiting the church?',
      'a': 'Yes, you can book services through the app if they are enabled for online booking by your church admin.',
    },
    {
      'category': 'Bookings',
      'q': 'What payment options are available?',
      'a': 'In the myParish app: Only online payment (GPay/Razorpay) is available.\n\nAt the church: Booking can be done through the church admin using cash or other methods.',
    },
    {
      'category': 'Bookings',
      'q': 'What happens after I book a service?',
      'a': 'A booking is created and a bill is generated. The church admin can view and manage your booking.',
    },
    {
      'category': 'Bookings',
      'q': 'Can I cancel or edit my booking?',
      'a': 'Currently, booking changes are handled by the church admin, so you need to contact them directly to make any modifications.',
    },
    {
      'category': 'Bookings',
      'q': 'Why is the service amount fixed?',
      'a': 'All service rates and split amounts are decided by the Diocese. Neither users nor church admins can change them.',
    },
    {
      'category': 'Priests',
      'q': 'How do I know if a priest is available?',
      'a': 'You can check the priest calendar in the app under the Priest tab to see their availability.',
    },
    {
      'category': 'Priests',
      'q': 'Why is the priest\'s phone number not visible?',
      'a': 'For privacy reasons, users cannot see priest phone numbers. Only basic details are shown in the directory.',
    },
    {
      'category': 'Events',
      'q': 'How do I view church events?',
      'a': 'Go to the Events section at the bottom of the screen. All upcoming events and mass timings are displayed there.',
    },
    {
      'category': 'Events',
      'q': 'Why are some events not visible to me?',
      'a': 'Only events marked as public by the church admin are visible to users in the app.',
    },
    {
      'category': 'Complaints',
      'q': 'Can I send complaints through the app?',
      'a': 'Yes, you can send complaints to both the church and the Diocese through the Complaints section in the app.',
    },
    {
      'category': 'Complaints',
      'q': 'Can I send complaints anonymously?',
      'a': 'Yes, the system allows you to send complaints anonymously.',
    },
    {
      'category': 'Complaints',
      'q': 'How do I know the status of my complaint?',
      'a': 'You can track your complaint status in the app. Statuses include:\n• Pending\n• Acknowledged\n• Resolved',
    },
    {
      'category': 'Notifications',
      'q': 'Why am I not receiving notifications?',
      'a': 'Possible reasons:\n• Notification not sent by admin yet\n• App notifications turned off on your device\n• Not connected to the correct church in your profile',
    },
    {
      'category': 'Account',
      'q': 'Can I change my personal details?',
      'a': 'Yes, you can edit your profile details from the menu → Edit Profile.',
    },
    {
      'category': 'Account',
      'q': 'Can multiple users from the same family use the app?',
      'a': 'Yes, each user can create their own account using a unique email address.',
    },
    {
      'category': 'Account',
      'q': 'What should I do if I forget my password?',
      'a': 'You can reset your password using the "Forgot Password" option on the login screen.',
    },
    {
      'category': 'Directory',
      'q': 'What is the directory feature?',
      'a': 'The directory shows details of churches and priests in your diocese. Users can view information but with limited contact access for privacy.',
    },
  ];

  List<Map<String, String>> get _filtered {
    if (_searchQuery.isEmpty) return _faqs;
    final q = _searchQuery.toLowerCase();
    return _faqs.where((f) =>
        f['q']!.toLowerCase().contains(q) ||
        f['a']!.toLowerCase().contains(q) ||
        f['category']!.toLowerCase().contains(q)).toList();
  }

  // Group filtered items by category
  Map<String, List<Map<String, String>>> get _grouped {
    final Map<String, List<Map<String, String>>> result = {};
    for (final faq in _filtered) {
      result.putIfAbsent(faq['category']!, () => []).add(faq);
    }
    return result;
  }

  static const Map<String, IconData> _categoryIcons = {
    'Registration': Icons.app_registration,
    'Bookings': Icons.book_online,
    'Priests': Icons.person,
    'Events': Icons.event,
    'Complaints': Icons.comment_outlined,
    'Notifications': Icons.notifications_outlined,
    'Account': Icons.manage_accounts,
    'Directory': Icons.search,
  };

  static const Map<String, Color> _categoryColors = {
    'Registration': Color(0xFF2196F3),
    'Bookings': Color(0xFF4CAF50),
    'Priests': Color(0xFF9C27B0),
    'Events': Color(0xFFFF9800),
    'Complaints': Color(0xFFF44336),
    'Notifications': Color(0xFF00BCD4),
    'Account': Color(0xFF607D8B),
    'Directory': Color(0xFF795548),
  };

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grouped = _grouped;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('FAQ'),
        backgroundColor: Theme.of(context).primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // ── Header + Search ───────────────────────────────────
          Container(
            color: Theme.of(context).primaryColor,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              children: [
                const Text(
                  'How can we help you?',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() {
                    _searchQuery = v;
                    _expandedIndex = null;
                  }),
                  style: const TextStyle(color: Colors.black87),
                  decoration: InputDecoration(
                    hintText: 'Search questions...',
                    hintStyle: TextStyle(color: Colors.grey[500]),
                    prefixIcon: const Icon(Icons.search, color: Color(0xFF2196F3)),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Colors.grey),
                            onPressed: () => setState(() {
                              _searchController.clear();
                              _searchQuery = '';
                              _expandedIndex = null;
                            }),
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(30),
                        borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),

          // ── FAQ List ──────────────────────────────────────────
          Expanded(
            child: grouped.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.search_off, size: 60, color: Colors.grey[400]),
                        const SizedBox(height: 12),
                        Text('No results for "$_searchQuery"',
                            style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                      ],
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Total count
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          '${_filtered.length} question${_filtered.length == 1 ? '' : 's'}',
                          style: TextStyle(fontSize: 13, color: Colors.grey[600]),
                        ),
                      ),

                      ...grouped.entries.map((entry) {
                        final category = entry.key;
                        final items = entry.value;
                        final color = _categoryColors[category] ?? const Color(0xFF2196F3);
                        final icon = _categoryIcons[category] ?? Icons.help_outline;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Category header ─────────────────
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8, top: 4),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: color.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Icon(icon, color: color, size: 16),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    category,
                                    style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        color: color,
                                        letterSpacing: 0.5),
                                  ),
                                ],
                              ),
                            ),

                            // ── Questions in category ───────────
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                boxShadow: [
                                  BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2)),
                                ],
                              ),
                              child: Column(
                                children: items.asMap().entries.map((e) {
                                  final idx = _faqs.indexOf(e.value);
                                  final isExpanded = _expandedIndex == idx;
                                  final isLast = e.key == items.length - 1;

                                  return Column(
                                    children: [
                                      InkWell(
                                        onTap: () => setState(() =>
                                            _expandedIndex =
                                                isExpanded ? null : idx),
                                        borderRadius: BorderRadius.vertical(
                                          top: e.key == 0
                                              ? const Radius.circular(14)
                                              : Radius.zero,
                                          bottom: isLast
                                              ? const Radius.circular(14)
                                              : Radius.zero,
                                        ),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 200),
                                          decoration: BoxDecoration(
                                            color: isExpanded
                                                ? color.withOpacity(0.04)
                                                : Colors.transparent,
                                            borderRadius: BorderRadius.vertical(
                                              top: e.key == 0
                                                  ? const Radius.circular(14)
                                                  : Radius.zero,
                                              bottom: isExpanded || isLast
                                                  ? const Radius.circular(14)
                                                  : Radius.zero,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 16, vertical: 14),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  // Q number badge
                                                  Container(
                                                    margin: const EdgeInsets.only(top: 2),
                                                    padding: const EdgeInsets.symmetric(
                                                        horizontal: 6, vertical: 2),
                                                    decoration: BoxDecoration(
                                                      color: color.withOpacity(0.12),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text(
                                                      'Q${_faqs.indexOf(e.value) + 1}',
                                                      style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight: FontWeight.bold,
                                                          color: color),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Text(
                                                      e.value['q']!,
                                                      style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: isExpanded
                                                              ? FontWeight.bold
                                                              : FontWeight.w500,
                                                          color: isExpanded
                                                              ? color
                                                              : Colors.black87,
                                                          height: 1.4),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  AnimatedRotation(
                                                    turns: isExpanded ? 0.5 : 0,
                                                    duration: const Duration(milliseconds: 200),
                                                    child: Icon(
                                                      Icons.keyboard_arrow_down,
                                                      color: isExpanded ? color : Colors.grey[400],
                                                      size: 22,
                                                    ),
                                                  ),
                                                ],
                                              ),

                                              // ── Answer ──────────────────
                                              AnimatedCrossFade(
                                                firstChild: const SizedBox.shrink(),
                                                secondChild: Padding(
                                                  padding: const EdgeInsets.only(
                                                      top: 12, left: 36),
                                                  child: Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      color: color.withOpacity(0.06),
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(
                                                          color: color.withOpacity(0.2)),
                                                    ),
                                                    child: Text(
                                                      e.value['a']!,
                                                      style: const TextStyle(
                                                          fontSize: 14,
                                                          color: Colors.black87,
                                                          height: 1.6),
                                                    ),
                                                  ),
                                                ),
                                                crossFadeState: isExpanded
                                                    ? CrossFadeState.showSecond
                                                    : CrossFadeState.showFirst,
                                                duration: const Duration(milliseconds: 200),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (!isLast)
                                        Divider(
                                            height: 1,
                                            color: Colors.grey[100],
                                            indent: 16,
                                            endIndent: 16),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                        );
                      }).toList(),

                      // Footer
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.blue.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Still need help? Contact your church admin or visit the parish office.',
                                style: TextStyle(
                                    fontSize: 13, color: Colors.blue[800], height: 1.4),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
