import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../providers/complaints_provider.dart';

// ─────────────────────── Models (Church Admin side) ───────────

class ChurchAdminComplaint {
  final String id;
  final String subject;
  final String description;
  final String category;
  final bool isAnonymous;
  final String status;
  final bool isAcknowledged;
  final DateTime createdAt;

  ChurchAdminComplaint({
    required this.id,
    required this.subject,
    required this.description,
    required this.category,
    required this.isAnonymous,
    required this.status,
    required this.isAcknowledged,
    required this.createdAt,
  });

  factory ChurchAdminComplaint.fromJson(Map<String, dynamic> json) {
    return ChurchAdminComplaint(
      id: json['id'],
      subject: json['subject'],
      description: json['description'],
      category: json['category'],
      isAnonymous: json['is_anonymous'] ?? false,
      status: json['status'] ?? 'pending',
      isAcknowledged: json['is_acknowledged'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}

class ChurchAdminComplaintNotification {
  final String id;
  final String complaintId;
  final String message;
  bool isRead;
  final DateTime createdAt;
  String? complaintSubject; // populated via join

  ChurchAdminComplaintNotification({
    required this.id,
    required this.complaintId,
    required this.message,
    required this.isRead,
    required this.createdAt,
    this.complaintSubject,
  });

  factory ChurchAdminComplaintNotification.fromJson(
      Map<String, dynamic> json) {
    return ChurchAdminComplaintNotification(
      id: json['id'],
      complaintId: json['complaint_id'],
      message: json['message'],
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
      complaintSubject:
      json['church_admin_complaints']?['subject'] as String?,
    );
  }
}

// ─────────────────────── Main Screen ──────────────────────────

class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({Key? key}) : super(key: key);

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _supabase = Supabase.instance.client;

  // Church admin complaint state (diocese state stays in provider)
  List<ChurchAdminComplaint> _churchAdminComplaints = [];
  List<ChurchAdminComplaintNotification> _churchAdminNotifications = [];
  String? _parishionerChurchId;
  String? _parishionerId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    // Diocese complaints — unchanged, still via provider
    final p = Provider.of<ComplaintsProvider>(context, listen: false);
    await Future.wait([p.fetchMyComplaints(), p.fetchNotifications()]);

    // Church admin complaints — handled directly here
    await _loadChurchAdminData();
  }

  Future<void> _loadChurchAdminData() async {
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) return;

      // Get parishioner id and church id
      final parishionerData = await _supabase
          .from('parishioners')
          .select('id, church_id')
          .eq('user_id', userId)
          .single();

      _parishionerId = parishionerData['id'];
      _parishionerChurchId = parishionerData['church_id'];

      if (_parishionerId == null) return;

      // Fetch church admin complaints submitted by this parishioner
      final complaintsData = await _supabase
          .from('church_admin_complaints')
          .select('*')
          .eq('parishioner_id', _parishionerId!)
          .order('created_at', ascending: false);

      // Fetch church admin complaint notifications for this parishioner
      final notificationsData = await _supabase
          .from('church_admin_complaint_notifications')
          .select('*, church_admin_complaints(subject)')
          .eq('parishioner_id', _parishionerId!)
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          _churchAdminComplaints = (complaintsData as List)
              .map((e) => ChurchAdminComplaint.fromJson(e))
              .toList();
          _churchAdminNotifications = (notificationsData as List)
              .map((e) => ChurchAdminComplaintNotification.fromJson(e))
              .toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading church admin complaints: $e');
    }
  }

  Future<void> _markChurchAdminNotificationRead(String notifId) async {
    try {
      await _supabase
          .from('church_admin_complaint_notifications')
          .update({'is_read': true}).eq('id', notifId);

      setState(() {
        final n = _churchAdminNotifications
            .firstWhere((n) => n.id == notifId);
        n.isRead = true;
      });
    } catch (e) {
      debugPrint('Error marking notification read: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header with tabs
        Container(
          color: Theme.of(context).primaryColor,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    const Icon(Icons.feedback, color: Colors.white),
                    const SizedBox(width: 12),
                    const Text(
                      'Complaints',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),

                  ],
                ),
              ),
              TabBar(
                controller: _tabController,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: const [
                  Tab(text: 'My Complaints', icon: Icon(Icons.list_alt)),
                  Tab(
                      text: 'Responses',
                      icon: Icon(Icons.mark_email_read)),
                ],
              ),
            ],
          ),
        ),

        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _MyComplaintsTab(
                onRefresh: _loadData,
                churchAdminComplaints: _churchAdminComplaints,
                parishionerChurchId: _parishionerChurchId,
                parishionerId: _parishionerId,
                onChurchAdminComplaintSubmitted: _loadChurchAdminData,
              ),
              _ResponsesTab(
                onRefresh: _loadData,
                churchAdminNotifications: _churchAdminNotifications,
                onMarkChurchAdminRead: _markChurchAdminNotificationRead,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────── My Complaints Tab ────────────────────────

class _MyComplaintsTab extends StatelessWidget {
  final VoidCallback onRefresh;
  final List<ChurchAdminComplaint> churchAdminComplaints;
  final String? parishionerChurchId;
  final String? parishionerId;
  final VoidCallback onChurchAdminComplaintSubmitted;

  const _MyComplaintsTab({
    required this.onRefresh,
    required this.churchAdminComplaints,
    required this.parishionerChurchId,
    required this.parishionerId,
    required this.onChurchAdminComplaintSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<ComplaintsProvider>(
      builder: (context, p, child) {
        if (p.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final hasAny =
            p.myComplaints.isNotEmpty || churchAdminComplaints.isNotEmpty;

        return RefreshIndicator(
          onRefresh: () async => onRefresh(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Submit button
              ElevatedButton.icon(
                onPressed: () => _showComplaintForm(context),
                icon: const Icon(Icons.add),
                label: const Text('Submit New Complaint'),
                style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16)),
              ),
              const SizedBox(height: 20),

              if (!hasAny) ...[
                _buildEmptyState(),
              ] else ...[
                Text(
                  '${p.myComplaints.length + churchAdminComplaints.length} Complaint(s)',
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey),
                ),
                const SizedBox(height: 12),

                // ── Church Admin Complaints ─────────────────
                if (churchAdminComplaints.isNotEmpty) ...[
                  _sectionLabel(
                    'Sent to Church Admin',
                    Icons.church,
                    Colors.teal,
                  ),
                  const SizedBox(height: 8),
                  ...churchAdminComplaints.map(
                          (c) => _buildChurchAdminComplaintCard(c)),
                  if (p.myComplaints.isNotEmpty)
                    const SizedBox(height: 8),
                ],

                // ── Diocese Complaints ──────────────────────
                if (p.myComplaints.isNotEmpty) ...[
                  _sectionLabel(
                    'Sent to Diocese',
                    Icons.account_balance,
                    Colors.indigo,
                  ),
                  const SizedBox(height: 8),
                  ...p.myComplaints.map(
                          (c) => _buildDioceseComplaintCard(context, c)),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String label, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: 0.3),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(Icons.feedback_outlined,
                size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text('No complaints submitted',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Tap the button above to submit a complaint',
              style:
              TextStyle(fontSize: 14, color: Colors.grey.shade600),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Card for church admin complaints (teal theme)
  Widget _buildChurchAdminComplaintCard(ChurchAdminComplaint c) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.teal.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.church,
                          size: 16, color: Colors.teal.shade600),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          c.subject,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(c.status),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.category,
                    size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(_formatCategory(c.category),
                    style: TextStyle(
                        fontSize: 13, color: Colors.grey.shade600)),
                if (c.isAnonymous) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.visibility_off,
                      size: 14, color: Colors.orange.shade600),
                  const SizedBox(width: 4),
                  Text('Anonymous',
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange.shade600)),
                ],
                const Spacer(),
                // "Church Admin" label
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.teal.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Church Admin',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.teal.shade700,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              c.description,
              style: TextStyle(
                  fontSize: 14, color: Colors.grey.shade700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (c.isAcknowledged) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle,
                        size: 16, color: Colors.green.shade700),
                    const SizedBox(width: 6),
                    Text(
                      'Acknowledged by Church Admin',
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.access_time,
                    size: 13, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  DateFormat('dd MMM yyyy').format(c.createdAt),
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Card for diocese complaints (unchanged styling)
  Widget _buildDioceseComplaintCard(
      BuildContext context, Complaint c) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(Icons.account_balance,
                          size: 16, color: Colors.indigo.shade400),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          c.subject,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusBadge(c.status),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.category,
                    size: 14, color: Colors.grey.shade600),
                const SizedBox(width: 6),
                Text(_formatCategory(c.category),
                    style: TextStyle(
                        fontSize: 13, color: Colors.grey.shade600)),
                if (c.isAnonymous) ...[
                  const SizedBox(width: 12),
                  Icon(Icons.visibility_off,
                      size: 14, color: Colors.orange.shade600),
                  const SizedBox(width: 4),
                  Text('Anonymous',
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange.shade600)),
                ],
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.indigo.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Diocese',
                    style: TextStyle(
                        fontSize: 11,
                        color: Colors.indigo.shade700,
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            if (c.churchName != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.church,
                      size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Text(c.churchName!,
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            ],
            if (c.priestName != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(Icons.person,
                      size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Text('Fr. ${c.priestName!}',
                      style: const TextStyle(fontSize: 13)),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Text(
              c.description,
              style: TextStyle(
                  fontSize: 14, color: Colors.grey.shade700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (c.isAcknowledged) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.check_circle,
                        size: 16, color: Colors.green.shade700),
                    const SizedBox(width: 6),
                    Text(
                      'Acknowledged by Diocese',
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Icon(Icons.access_time,
                    size: 13, color: Colors.grey.shade500),
                const SizedBox(width: 4),
                Text(
                  DateFormat('dd MMM yyyy').format(c.createdAt),
                  style: TextStyle(
                      fontSize: 12, color: Colors.grey.shade500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String label;
    IconData icon;
    switch (status) {
      case 'acknowledged':
        color = Colors.green;
        label = 'Acknowledged';
        icon = Icons.check_circle;
        break;
      case 'resolved':
        color = Colors.blue;
        label = 'Resolved';
        icon = Icons.verified;
        break;
      default:
        color = Colors.orange;
        label = 'Pending';
        icon = Icons.pending;
    }
    return Container(
      padding:
      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  String _formatCategory(String cat) {
    const map = {
      'facility': 'Facility Issue',
      'service': 'Service Quality',
      'priest_conduct': 'Priest Conduct',
      'financial': 'Financial Issue',
      'other': 'Other',
    };
    return map[cat] ?? cat;
  }

  void _showComplaintForm(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => ComplaintFormSheet(
        parishionerChurchId: parishionerChurchId,
        parishionerId: parishionerId,
        onChurchAdminSubmitted: onChurchAdminComplaintSubmitted,
      ),
    );
  }
}

// ─────────────────── Complaint Form Sheet ─────────────────────

class ComplaintFormSheet extends StatefulWidget {
  final String? parishionerChurchId;
  final String? parishionerId;
  final VoidCallback onChurchAdminSubmitted;

  const ComplaintFormSheet({
    Key? key,
    required this.parishionerChurchId,
    required this.parishionerId,
    required this.onChurchAdminSubmitted,
  }) : super(key: key);

  @override
  State<ComplaintFormSheet> createState() => _ComplaintFormSheetState();
}

class _ComplaintFormSheetState extends State<ComplaintFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _subjectController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _supabase = Supabase.instance.client;

  String _selectedCategory = 'facility';
  String? _selectedChurchId;
  String? _selectedPriestId;
  bool _isAnonymous = false;
  bool _isLoading = false;

  // 'diocese' or 'church_admin'
  late String _sendTo;

  List<Map<String, dynamic>> _churches = [];
  List<Map<String, dynamic>> _priests = [];

  @override
  void initState() {
    super.initState();
    _sendTo = widget.parishionerChurchId != null ? 'church_admin' : 'diocese';
    _loadDropdownData();
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadDropdownData() async {
    try {
      final churchData = await _supabase
          .from('churches')
          .select('id, name')
          .order('name');
      final priestData = await _supabase
          .from('priests')
          .select('id, name')
          .eq('is_active', true)
          .order('name');
      setState(() {
        _churches =
        List<Map<String, dynamic>>.from(churchData);
        _priests = List<Map<String, dynamic>>.from(priestData);
      });
    } catch (e) {
      debugPrint('Error loading dropdown data: $e');
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (_sendTo == 'church_admin') {
        await _submitToChurchAdmin();
      } else {
        await _submitToDiocese();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to submit: ${e.toString()}'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Submit to church admin (new table) ──────────────────────
  Future<void> _submitToChurchAdmin() async {
    if (widget.parishionerChurchId == null) {
      throw Exception(
          'No church assigned to your profile. Cannot send to Church Admin.');
    }

    await _supabase.from('church_admin_complaints').insert({
      'parishioner_id':
      _isAnonymous ? null : widget.parishionerId,
      'church_id': widget.parishionerChurchId,
      'category': _selectedCategory,
      'subject': _subjectController.text.trim(),
      'description': _descriptionController.text.trim(),
      'is_anonymous': _isAnonymous,
      'status': 'pending',
    });

    if (mounted) {
      Navigator.pop(context);
      widget.onChurchAdminSubmitted();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.teal,
          content: Row(
            children: const [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Complaint Submitted!',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    Text(
                      'Your complaint has been sent to your Church Admin.',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  // ── Submit to diocese (existing provider, unchanged) ────────
  Future<void> _submitToDiocese() async {
    final provider =
    Provider.of<ComplaintsProvider>(context, listen: false);
    await provider.submitComplaint(
      category: _selectedCategory,
      subject: _subjectController.text.trim(),
      description: _descriptionController.text.trim(),
      churchId: _selectedChurchId,
      priestId: _selectedPriestId,
      isAnonymous: _isAnonymous,
    );
    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.green,
          content: Row(
            children: const [
              Icon(Icons.check_circle, color: Colors.white),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Complaint Submitted!',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white)),
                    Text(
                      'Your complaint has been registered with the Diocese.',
                      style: TextStyle(
                          color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 1.0,
      expand: false,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            24,
            16,
            24,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                const Text('Submit Complaint',
                    style: TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('Your feedback helps us improve',
                    style: TextStyle(
                        fontSize: 14, color: Colors.grey.shade600)),
                const SizedBox(height: 24),

                // ── Send To selector ──────────────────────────
                const Text('Send To',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _SendToOption(
                        icon: Icons.account_balance,
                        label: 'Diocese',
                        subtitle: 'For serious or structural issues',
                        color: Colors.indigo,
                        selected: _sendTo == 'diocese',
                        onTap: () =>
                            setState(() => _sendTo = 'diocese'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _SendToOption(
                        icon: Icons.church,
                        label: 'Church',
                        subtitle: 'For local church issues',
                        color: Colors.teal,
                        selected: _sendTo == 'church_admin',
                        onTap: () => setState(
                                () => _sendTo = 'church_admin'),
                        disabled: widget.parishionerChurchId == null,
                      ),
                    ),
                  ],
                ),

                // Info banner for church admin
                if (_sendTo == 'church_admin') ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.teal.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                          color: Colors.teal.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline,
                            color: Colors.teal.shade700, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This complaint will be sent directly to your church admin.',
                            style: TextStyle(
                                fontSize: 12,
                                color: Colors.teal.shade800),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Category
                DropdownButtonFormField<String>(
                  value: _selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    prefixIcon: Icon(Icons.category),
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: 'facility',
                        child: Text('Facility Issue')),
                    DropdownMenuItem(
                        value: 'service',
                        child: Text('Service Quality')),
                    DropdownMenuItem(
                        value: 'priest_conduct',
                        child: Text('Priest Conduct')),
                    DropdownMenuItem(
                        value: 'financial',
                        child: Text('Financial Issue')),
                    DropdownMenuItem(
                        value: 'other', child: Text('Other')),
                  ],
                  onChanged: (v) =>
                      setState(() => _selectedCategory = v!),
                ),
                const SizedBox(height: 16),

                // Church + Priest dropdowns only for diocese
                if (_sendTo == 'diocese') ...[
                  DropdownButtonFormField<String>(
                    value: _selectedChurchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Related Church (Optional)',
                      prefixIcon: Icon(Icons.church),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                          value: null, child: Text('None')),
                      ..._churches.map((c) => DropdownMenuItem<String>(
                        value: c['id'],
                        child: Text(c['name']),
                      )),
                    ],
                    onChanged: (v) =>
                        setState(() => _selectedChurchId = v),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    value: _selectedPriestId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Related Priest (Optional)',
                      prefixIcon: Icon(Icons.person),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                          value: null, child: Text('None')),
                      ..._priests.map((p) => DropdownMenuItem<String>(
                        value: p['id'],
                        child: Text('Fr. ${p['name']}'),
                      )),
                    ],
                    onChanged: (v) =>
                        setState(() => _selectedPriestId = v),
                  ),
                  const SizedBox(height: 16),
                ],

                // Subject
                TextFormField(
                  controller: _subjectController,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    hintText: 'Brief title of your complaint',
                    prefixIcon: Icon(Icons.subject),
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Subject is required'
                      : null,
                ),
                const SizedBox(height: 16),

                // Description
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Describe your complaint in detail...',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) {
                      return 'Description is required';
                    }
                    if (v.length < 20) {
                      return 'Please provide more details (min 20 characters)';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Anonymous toggle
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isAnonymous
                        ? Colors.orange.shade50
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isAnonymous
                          ? Colors.orange.shade200
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _isAnonymous
                            ? Icons.visibility_off
                            : Icons.visibility,
                        color: _isAnonymous
                            ? Colors.orange.shade700
                            : Colors.grey.shade600,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Submit Anonymously',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold)),
                            Text(
                              _isAnonymous
                                  ? 'Your identity will be hidden'
                                  : 'Your name will be visible',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isAnonymous,
                        onChanged: (v) =>
                            setState(() => _isAnonymous = v),
                        activeColor: Colors.orange,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Submit
                ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                    backgroundColor: _sendTo == 'church_admin'
                        ? Colors.teal
                        : null,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                      : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.send),
                      const SizedBox(width: 8),
                      Text(
                        _sendTo == 'church_admin'
                            ? 'Send to Church Admin'
                            : 'Submit to Diocese',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────── Send To Option Widget ────────────────────

class _SendToOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final bool disabled;

  const _SendToOption({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.selected,
    required this.onTap,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = disabled ? Colors.grey : color;
    return GestureDetector(
      onTap: disabled ? null : onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? effectiveColor.withOpacity(0.1)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? effectiveColor : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(icon,
                color: selected ? effectiveColor : Colors.grey,
                size: 28),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: selected ? effectiveColor : Colors.grey,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              disabled ? 'No church assigned' : subtitle,
              style: TextStyle(
                fontSize: 10,
                color: Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────── Responses Tab ────────────────────────────

class _ResponsesTab extends StatelessWidget {
  final VoidCallback onRefresh;
  final List<ChurchAdminComplaintNotification> churchAdminNotifications;
  final Future<void> Function(String) onMarkChurchAdminRead;

  const _ResponsesTab({
    required this.onRefresh,
    required this.churchAdminNotifications,
    required this.onMarkChurchAdminRead,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<ComplaintsProvider>(
      builder: (context, p, child) {
        final hasAny = p.notifications.isNotEmpty ||
            churchAdminNotifications.isNotEmpty;

        return RefreshIndicator(
          onRefresh: () async => onRefresh(),
          child: hasAny
              ? ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Church admin responses
              if (churchAdminNotifications.isNotEmpty) ...[
                _sectionLabel(
                    'From Church Admin', Icons.church,
                    Colors.teal),
                const SizedBox(height: 8),
                ...churchAdminNotifications.map((n) =>
                    _buildChurchAdminNotifCard(context, n)),
                if (p.notifications.isNotEmpty)
                  const SizedBox(height: 8),
              ],
              // Diocese responses
              if (p.notifications.isNotEmpty) ...[
                _sectionLabel('From Diocese',
                    Icons.account_balance, Colors.indigo),
                const SizedBox(height: 8),
                ...p.notifications.map((n) =>
                    _buildDioceseNotifCard(context, n, p)),
              ],
            ],
          )
              : ListView(
            children: [
              SizedBox(
                height:
                MediaQuery.of(context).size.height * 0.5,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.mark_email_unread_outlined,
                          size: 80, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      const Text('No responses yet',
                          style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(
                        'Diocese or Church Admin will respond here',
                        style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionLabel(String label, IconData icon, Color color) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: color,
              letterSpacing: 0.3),
        ),
      ],
    );
  }

  // Church admin notification card (teal)
  Widget _buildChurchAdminNotifCard(
      BuildContext context, ChurchAdminComplaintNotification n) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: n.isRead ? Colors.white : Colors.teal.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: n.isRead
              ? Colors.transparent
              : Colors.teal.shade200,
        ),
      ),
      child: InkWell(
        onTap: () {
          if (!n.isRead) onMarkChurchAdminRead(n.id);
          _showResponseDetail(
            context,
            title: 'Church Admin Response',
            subject: n.complaintSubject,
            message: n.message,
            createdAt: n.createdAt,
            color: Colors.teal,
            icon: Icons.church,
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.teal.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.church,
                        color: Colors.teal.shade700, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Church Admin Response',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                        if (n.complaintSubject != null)
                          Text('Re: ${n.complaintSubject}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                  if (!n.isRead)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                          color: Colors.teal,
                          shape: BoxShape.circle),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(n.message,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.access_time,
                      size: 12, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('dd MMM yyyy, hh:mm a')
                        .format(n.createdAt),
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Diocese notification card (unchanged)
  Widget _buildDioceseNotifCard(BuildContext context,
      ComplaintNotification n, ComplaintsProvider p) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: n.isRead ? Colors.white : Colors.blue.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: n.isRead
              ? Colors.transparent
              : Colors.blue.shade200,
        ),
      ),
      child: InkWell(
        onTap: () {
          if (!n.isRead) p.markNotificationRead(n.id);
          _showResponseDetail(
            context,
            title: 'Diocese Response',
            subject: n.complaintSubject,
            message: n.message,
            createdAt: n.createdAt,
            color: Colors.green,
            icon: Icons.account_balance,
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_circle,
                        color: Colors.green.shade700, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Diocese Response',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15)),
                        if (n.complaintSubject != null)
                          Text('Re: ${n.complaintSubject}',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                  if (!n.isRead)
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(
                          color: Colors.blue, shape: BoxShape.circle),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(n.message,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Icon(Icons.access_time,
                      size: 12, color: Colors.grey.shade500),
                  const SizedBox(width: 4),
                  Text(
                    DateFormat('dd MMM yyyy, hh:mm a')
                        .format(n.createdAt),
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey.shade500),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showResponseDetail(
      BuildContext context, {
        required String title,
        required String? subject,
        required String message,
        required DateTime createdAt,
        required Color color,
        required IconData icon,
      }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius:
        BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      if (subject != null)
                        Text('Re: $subject',
                            style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
            Text(message,
                style: const TextStyle(fontSize: 15, height: 1.6)),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(Icons.access_time,
                    size: 14, color: Colors.grey.shade500),
                const SizedBox(width: 6),
                Text(
                  DateFormat('dd MMM yyyy, hh:mm a')
                      .format(createdAt),
                  style: TextStyle(
                      fontSize: 13, color: Colors.grey.shade500),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}