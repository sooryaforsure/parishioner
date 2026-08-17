import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

final supabase = Supabase.instance.client;

class ParishionerNotificationsScreen extends StatefulWidget {
  const ParishionerNotificationsScreen({super.key});

  @override
  State<ParishionerNotificationsScreen> createState() =>
      _ParishionerNotificationsScreenState();
}

class _ParishionerNotificationsScreenState
    extends State<ParishionerNotificationsScreen> {
  List<NotificationWithReadStatus> notifications = [];
  bool isLoading = true;
  String? parishionerId;
  String? churchId;

  static const Color _primaryBlue = Color(0xFF1976D2);
  static const Color _bgColor = Color(0xFFF5F5F5);

  @override
  void initState() {
    super.initState();
    _loadParishionerInfo();
  }

  Future<void> _loadParishionerInfo() async {
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      final parishData = await supabase
          .from('parishioners')
          .select('id, church_id')
          .eq('user_id', userId)
          .single();

      parishionerId = parishData['id'];
      churchId = parishData['church_id'];

      await _loadNotifications();
    } catch (e) {
      debugPrint('Error loading parishioner info: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _loadNotifications() async {
    if (churchId == null || parishionerId == null) return;

    try {
      setState(() => isLoading = true);

      final notifData = await supabase
          .from('parishioner_notifications')
          .select('*, church_admins!sent_by_admin_id(name)')
          .eq('church_id', churchId!)
          .order('sent_at', ascending: false);

      final readData = await supabase
          .from('parishioner_notification_reads')
          .select('notification_id, read_at')
          .eq('parishioner_id', parishionerId!);

      final readMap = <String, DateTime>{};
      for (final read in readData) {
        readMap[read['notification_id']] = DateTime.parse(read['read_at']);
      }

      setState(() {
        notifications = (notifData as List).map((n) {
          return NotificationWithReadStatus(
            id: n['id'],
            title: n['title'],
            message: n['message'],
            sentAt: DateTime.parse(n['sent_at']),
            sentByName: n['church_admins']?['name'] ?? 'Church Admin',
            isRead: readMap.containsKey(n['id']),
            readAt: readMap[n['id']],
          );
        }).toList();
        isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading notifications: $e');
      setState(() => isLoading = false);
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    if (parishionerId == null) return;
    try {
      await supabase.from('parishioner_notification_reads').insert({
        'notification_id': notificationId,
        'parishioner_id': parishionerId,
      });
      setState(() {
        final idx = notifications.indexWhere((n) => n.id == notificationId);
        if (idx != -1) {
          notifications[idx] = notifications[idx].copyWith(
            isRead: true,
            readAt: DateTime.now(),
          );
        }
      });
    } catch (e) {
      if (!e.toString().contains('duplicate')) {
        debugPrint('Error marking as read: $e');
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (parishionerId == null) return;
    try {
      final unreadNotifs = notifications.where((n) => !n.isRead).toList();
      for (final notif in unreadNotifs) {
        await supabase.from('parishioner_notification_reads').insert({
          'notification_id': notif.id,
          'parishioner_id': parishionerId,
        });
      }
      await _loadNotifications();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('All notifications marked as read'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error marking all as read: $e');
    }
  }

  int get unreadCount => notifications.where((n) => !n.isRead).length;

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bgColor,
      appBar: _buildAppBar(),
      body: isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _primaryBlue))
          : notifications.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                  color: _primaryBlue,
                  onRefresh: _loadNotifications,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    itemCount: notifications.length,
                    itemBuilder: (context, index) {
                      return _buildNotificationTile(notifications[index]);
                    },
                  ),
                ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _primaryBlue,
      foregroundColor: Colors.white,
      elevation: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Notifications',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
          ),
          if (!isLoading && unreadCount > 0)
            Text(
              '$unreadCount unread message${unreadCount == 1 ? '' : 's'}',
              style:
                  const TextStyle(fontSize: 12, color: Colors.white70),
            ),
        ],
      ),
      actions: [
        if (!isLoading && notifications.any((n) => !n.isRead))
          TextButton.icon(
            onPressed: _markAllAsRead,
            icon: const Icon(Icons.done_all,
                size: 16, color: Colors.white),
            label: const Text(
              'Mark all read',
              style: TextStyle(color: Colors.white, fontSize: 13),
            ),
          ),
        const SizedBox(width: 4),
      ],
    );
  }

  // ─── Empty State ──────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(Icons.inbox_outlined,
                size: 48, color: Colors.grey.shade400),
          ),
          const SizedBox(height: 24),
          Text(
            'No notifications yet',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Church announcements will appear here.',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  // ─── Notification Tile ────────────────────────────────────────────────────

  Widget _buildNotificationTile(NotificationWithReadStatus notif) {
    final initial = notif.sentByName.isNotEmpty
        ? notif.sentByName[0].toUpperCase()
        : 'C';

    return GestureDetector(
      onTap: () {
        if (!notif.isRead) _markAsRead(notif.id);
        _showNotificationDetail(notif);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: notif.isRead
              ? Border.all(color: Colors.grey.shade200)
              : Border(
                  left: BorderSide(color: _primaryBlue, width: 4),
                  top: BorderSide(color: Colors.grey.shade200),
                  right: BorderSide(color: Colors.grey.shade200),
                  bottom: BorderSide(color: Colors.grey.shade200),
                ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: notif.isRead ? 16 : 12,
            right: 16,
            top: 14,
            bottom: 14,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title row + unread dot
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            notif.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: notif.isRead
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                              color: const Color(0xFF1A1A2E),
                            ),
                          ),
                        ),
                        if (!notif.isRead)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: const BoxDecoration(
                              color: _primaryBlue,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),

                    // Message preview
                    Text(
                      notif.message,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Footer: sender + time
                    Row(
                      children: [
                        Icon(Icons.person_outline,
                            size: 13, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Text(
                          notif.sentByName,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Icon(Icons.schedule,
                            size: 13, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimestamp(notif.sentAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Detail Bottom Sheet ──────────────────────────────────────────────────

  void _showNotificationDetail(NotificationWithReadStatus notif) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 8),
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),

                // Blue header band
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
                  color: const Color(0xFFF0F7FF),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status chip
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: notif.isRead
                              ? Colors.grey.shade200
                              : const Color(0xFFE3F2FD),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              notif.isRead
                                  ? Icons.mark_email_read_outlined
                                  : Icons.mark_email_unread_outlined,
                              size: 13,
                              color: notif.isRead
                                  ? Colors.grey.shade600
                                  : _primaryBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              notif.isRead ? 'Read' : 'Unread',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: notif.isRead
                                    ? Colors.grey.shade600
                                    : _primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        notif.title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1A1A2E),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: const Color(0xFFE3F2FD),
                            child: Text(
                              notif.sentByName.isNotEmpty
                                  ? notif.sentByName[0].toUpperCase()
                                  : 'C',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: _primaryBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                notif.sentByName,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF1A1A2E),
                                ),
                              ),
                              Text(
                                DateFormat('MMM dd, yyyy • hh:mm a')
                                    .format(notif.sentAt),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Message body
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MESSAGE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: Color(0xFF1976D2),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        notif.message,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.7,
                          color: Color(0xFF333333),
                        ),
                      ),

                      if (notif.readAt != null) ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: Colors.green.shade200),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_outline,
                                  size: 16, color: Colors.green.shade700),
                              const SizedBox(width: 8),
                              Text(
                                'Read on ${DateFormat('MMM dd, yyyy • hh:mm a').format(notif.readAt!)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryBlue,
                            foregroundColor: Colors.white,
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Dismiss',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM dd, yyyy').format(dt);
  }
}

// ─── Notification Model ───────────────────────────────────────────────────────

class NotificationWithReadStatus {
  final String id;
  final String title;
  final String message;
  final DateTime sentAt;
  final String sentByName;
  final bool isRead;
  final DateTime? readAt;

  NotificationWithReadStatus({
    required this.id,
    required this.title,
    required this.message,
    required this.sentAt,
    required this.sentByName,
    required this.isRead,
    this.readAt,
  });

  NotificationWithReadStatus copyWith({bool? isRead, DateTime? readAt}) {
    return NotificationWithReadStatus(
      id: id,
      title: title,
      message: message,
      sentAt: sentAt,
      sentByName: sentByName,
      isRead: isRead ?? this.isRead,
      readAt: readAt ?? this.readAt,
    );
  }
}
