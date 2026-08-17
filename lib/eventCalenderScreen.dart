import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({Key? key}) : super(key: key);

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  final _supabase = Supabase.instance.client;

  List<RecurringEvent> _recurringEvents = [];
  Map<String, List<OneTimeEvent>> _oneTimeEventsByDate = {};

  bool _isLoading = true;
  String? _error;

  // ── Church selection state ────────────────────────────────────
  String? _myChurchId;
  String? _myChurchName;

  // Forane + church picker data
  List<Map<String, dynamic>> _foranes = [];
  List<Map<String, dynamic>> _churchesInForane = [];
  String? _pickerForaneId;
  bool _isPickerLoading = false;

  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  CalendarFormat _calendarFormat = CalendarFormat.month;

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  // ── Init: load profile church, then load events ───────────────
  Future<void> _initLoad() async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final userId = _supabase.auth.currentUser?.id;
      if (userId == null) throw Exception('Not authenticated');

      final parishionerData = await _supabase
          .from('parishioners')
          .select('church_id, churches(name)')
          .eq('user_id', userId)
          .single();

      _myChurchId = parishionerData['church_id'];
      _myChurchName = parishionerData['churches']?['name'] ?? 'My Church';

      // Load foranes for the picker
      final foraneData = await _supabase
          .from('foranes')
          .select('id, name')
          .order('name');
      _foranes = List<Map<String, dynamic>>.from(foraneData);

      if (_myChurchId != null) {
        await _loadEventsForChurch(_myChurchId!);
      } else {
        setState(() {
          _isLoading = false;
          _error = "No church associated with your profile. Please select one.";
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  Future<void> _loadEventsForChurch(String churchId) async {
    setState(() { _isLoading = true; _error = null; });
    try {
      final results = await Future.wait([
        _supabase
            .from('recurring_events')
            .select('*')
            .eq('church_id', churchId)
            .eq('is_active', true),
        _supabase
            .from('church_admin_events')
            .select('*')
            .eq('church_id', churchId)
            .order('event_date', ascending: true),
      ]);

      final recurringData = results[0] as List;
      final oneTimeData = results[1] as List;

      final Map<String, List<OneTimeEvent>> oneTimeMap = {};
      for (final json in oneTimeData) {
        final event = OneTimeEvent.fromJson(json);
        oneTimeMap.putIfAbsent(event.eventDate, () => []).add(event);
      }

      if (mounted) {
        setState(() {
          _recurringEvents =
              recurringData.map((e) => RecurringEvent.fromJson(e)).toList();
          _oneTimeEventsByDate = oneTimeMap;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _isLoading = false; });
    }
  }

  // ── Update parishioner's church in database ──────────────────
  Future<void> _updateParishionerChurch(String newChurchId, String newChurchName, String newForaneId) async {
    final userId = _supabase.auth.currentUser?.id;
    if (userId == null) return;

    // Optional: show loading overlay while updating database
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator(color: Color(0xFF2196F3))),
    );

    try {
      // 1. Update both church_id and forane_id in the database
      await _supabase
          .from('parishioners')
          .update({
        'church_id': newChurchId,
        'forane_id': newForaneId,
      })
          .eq('user_id', userId);

      // Dismiss the loading dialog
      if (mounted) Navigator.pop(context);

      // 2. Update local state
      if (mounted) {
        setState(() {
          _myChurchId = newChurchId;
          _myChurchName = newChurchName;
        });

        // 3. Reload events for the newly selected church
        _loadEventsForChurch(newChurchId);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully updated your church to $newChurchName'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      // Dismiss the loading dialog
      if (mounted) Navigator.pop(context);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update church: ${e.toString()}'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ── Picker: load churches for a forane ───────────────────────
  Future<void> _loadChurchesForForane(String foraneId) async {
    setState(() { _isPickerLoading = true; _churchesInForane = []; });
    try {
      final data = await _supabase
          .from('churches')
          .select('id, name')
          .eq('forane_id', foraneId)
          .order('name');
      if (mounted) {
        setState(() {
          _churchesInForane = List<Map<String, dynamic>>.from(data);
          _isPickerLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isPickerLoading = false);
    }
  }

  // ── Open church picker bottom sheet ──────────────────────────
  void _showChurchPicker() {
    _pickerForaneId = null;
    _churchesInForane = [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          return DraggableScrollableSheet(
            initialChildSize: 0.75,
            minChildSize: 0.4,
            maxChildSize: 0.92,
            expand: false,
            builder: (context, scrollController) {
              return Column(
                children: [
                  // Handle + title
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Column(
                      children: [
                        Center(
                          child: Container(
                            width: 40, height: 4,
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Row(
                          children: [
                            Icon(Icons.church, color: Color(0xFF2196F3)),
                            SizedBox(width: 10),
                            Text(
                              'Change My Church',
                              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select your new home parish to see its schedule',
                          style: TextStyle(fontSize: 13, color: Colors.grey[500]),
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1),
                      ],
                    ),
                  ),

                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                      itemCount: _foranes.length,
                      itemBuilder: (context, index) {
                        final forane = _foranes[index];
                        final isExpanded = _pickerForaneId == forane['id'];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ── Forane row ──────────────────────────────
                            GestureDetector(
                              onTap: () async {
                                if (isExpanded) {
                                  // Collapse
                                  setSheetState(() {
                                    _pickerForaneId = null;
                                    _churchesInForane = [];
                                  });
                                } else {
                                  setSheetState(() {
                                    _pickerForaneId = forane['id'];
                                    _churchesInForane = [];
                                    _isPickerLoading = true;
                                  });
                                  await _loadChurchesForForane(forane['id']);
                                  setSheetState(() {});
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                margin: const EdgeInsets.only(bottom: 2),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 13),
                                decoration: BoxDecoration(
                                  color: isExpanded
                                      ? const Color(0xFF2196F3).withOpacity(0.08)
                                      : Colors.grey[50],
                                  borderRadius: isExpanded
                                      ? const BorderRadius.vertical(
                                      top: Radius.circular(10))
                                      : BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isExpanded
                                        ? const Color(0xFF2196F3).withOpacity(0.4)
                                        : Colors.grey[200]!,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.location_city,
                                      size: 18,
                                      color: isExpanded
                                          ? const Color(0xFF2196F3)
                                          : Colors.grey[600],
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        forane['name'],
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: isExpanded
                                              ? FontWeight.bold
                                              : FontWeight.normal,
                                          color: isExpanded
                                              ? const Color(0xFF2196F3)
                                              : Colors.black87,
                                        ),
                                      ),
                                    ),
                                    AnimatedRotation(
                                      turns: isExpanded ? 0.25 : 0,
                                      duration: const Duration(milliseconds: 150),
                                      child: Icon(
                                        Icons.keyboard_arrow_right,
                                        color: isExpanded
                                            ? const Color(0xFF2196F3)
                                            : Colors.grey[400],
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // ── Churches inline below forane ────────────
                            if (isExpanded)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: const Color(0xFF2196F3)
                                          .withOpacity(0.3)),
                                  borderRadius: const BorderRadius.vertical(
                                      bottom: Radius.circular(10)),
                                ),
                                child: _isPickerLoading
                                    ? const Padding(
                                  padding:
                                  EdgeInsets.symmetric(vertical: 20),
                                  child: Center(
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFF2196F3)),
                                  ),
                                )
                                    : _churchesInForane.isEmpty
                                    ? Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Center(
                                    child: Text(
                                      'No churches in this forane',
                                      style: TextStyle(
                                          color: Colors.grey[500],
                                          fontSize: 13),
                                    ),
                                  ),
                                )
                                    : Column(
                                  children: _churchesInForane
                                      .asMap()
                                      .entries
                                      .map((entry) {
                                    final i = entry.key;
                                    final church = entry.value;
                                    final isCurrent = church['id'] == _myChurchId;
                                    final isLast = i == _churchesInForane.length - 1;

                                    return Column(
                                      children: [
                                        GestureDetector(
                                          onTap: () {
                                            Navigator.pop(context);
                                            if (church['id'] != _myChurchId) {
                                              // Call the update method to save to DB
                                              _updateParishionerChurch(
                                                  church['id'],
                                                  church['name'],
                                                  forane['id']
                                              );
                                            }
                                          },
                                          child: Container(
                                            color: isCurrent
                                                ? const Color(0xFF4CAF50)
                                                .withOpacity(0.07)
                                                : Colors.white,
                                            padding:
                                            const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 12),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  Icons.church,
                                                  size: 16,
                                                  color: isCurrent
                                                      ? const Color(0xFF4CAF50)
                                                      : Colors.grey[400],
                                                ),
                                                const SizedBox(width: 10),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        church['name'],
                                                        style: TextStyle(
                                                          fontSize: 14,
                                                          fontWeight: isCurrent
                                                              ? FontWeight.bold
                                                              : FontWeight.normal,
                                                          color: isCurrent
                                                              ? const Color(0xFF4CAF50)
                                                              : Colors.black87,
                                                        ),
                                                      ),
                                                      if (isCurrent)
                                                        Text(
                                                          'Your current church',
                                                          style: TextStyle(
                                                              fontSize: 11,
                                                              color: Colors.green[600]),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                if (isCurrent)
                                                  const Icon(
                                                      Icons.check_circle,
                                                      color: Color(0xFF4CAF50),
                                                      size: 18),
                                              ],
                                            ),
                                          ),
                                        ),
                                        if (!isLast)
                                          Divider(
                                            height: 1,
                                            color: Colors.grey[100],
                                            indent: 42,
                                          ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),

                            if (!isExpanded) const SizedBox(height: 6),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // ── Event helpers ─────────────────────────────────────────────
  List<RecurringEvent> _getRecurringEventsForDay(DateTime day) {
    final dayName = DateFormat('EEEE').format(day);
    return _recurringEvents
        .where((event) => event.dayOfWeek == dayName)
        .toList();
  }

  List<OneTimeEvent> _getOneTimeEventsForDay(DateTime day) {
    final key = DateFormat('yyyy-MM-dd').format(day);
    return _oneTimeEventsByDate[key] ?? [];
  }

  List _getAllEventsForDay(DateTime day) => [
    ..._getRecurringEventsForDay(day),
    ..._getOneTimeEventsForDay(day),
  ];

  // ── Build ─────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFF2196F3)));
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 60, color: Colors.red),
              const SizedBox(height: 16),
              Text('Error loading schedule',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 24),
              ElevatedButton(
                  onPressed: _initLoad, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final selectedRecurring = _getRecurringEventsForDay(_selectedDay);
    final selectedOneTime = _getOneTimeEventsForDay(_selectedDay);
    final hasAnyEvents =
        selectedRecurring.isNotEmpty || selectedOneTime.isNotEmpty;

    return RefreshIndicator(
      onRefresh: () => _myChurchId != null ? _loadEventsForChurch(_myChurchId!) : Future.value(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ── Header ──────────────────────────────────────
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Parish Schedule',
                style:
                TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: () => _myChurchId != null ? _loadEventsForChurch(_myChurchId!) : null,
              ),
            ],
          ),
          const SizedBox(height: 12),

          // ── Simplified Church selector banner ─────────────
          GestureDetector(
            onTap: _showChurchPicker,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F2FD),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFF2196F3).withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2196F3).withOpacity(0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.church,
                      size: 18,
                      color: Color(0xFF2196F3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Your home parish',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF2196F3),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _myChurchName ?? 'Select a church',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.edit,
                    color: Color(0xFF2196F3),
                    size: 20,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // ── Calendar ─────────────────────────────────────
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12)),
            child: TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              availableGestures: AvailableGestures.none,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              calendarFormat: _calendarFormat,
              eventLoader: _getAllEventsForDay,
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onFormatChanged: (format) {
                setState(() => _calendarFormat = format);
              },
              onPageChanged: (focusedDay) {
                _focusedDay = focusedDay;
              },
              calendarStyle: CalendarStyle(
                todayDecoration: BoxDecoration(
                  color:
                  Theme.of(context).primaryColor.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  color: Theme.of(context).primaryColor,
                  shape: BoxShape.circle,
                ),
                markerDecoration: const BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                ),
                markersMaxCount: 1,
                markerSize: 6.0,
                markerMargin: const EdgeInsets.only(top: 8),
              ),
              headerStyle: const HeaderStyle(
                formatButtonVisible: true,
                titleCentered: true,
                formatButtonTextStyle: TextStyle(fontSize: 14.0),
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ── Selected day label ────────────────────────────
          if (hasAnyEvents)
            Text(
              'Schedule for ${DateFormat('EEEE, MMMM d').format(_selectedDay)}',
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold),
            ),
          if (hasAnyEvents) const SizedBox(height: 12),

          // ── One-time events ───────────────────────────────
          if (selectedOneTime.isNotEmpty) ...[
            ...selectedOneTime
                .map((event) => _buildOneTimeEventCard(event)),
            if (selectedRecurring.isNotEmpty) const SizedBox(height: 4),
          ],

          // ── Recurring events ──────────────────────────────
          if (selectedRecurring.isNotEmpty)
            ...selectedRecurring
                .map((event) => _buildRecurringEventCard(event)),

          // ── Empty state ───────────────────────────────────
          if (!hasAnyEvents)
            Card(
              elevation: 0,
              color: Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  children: [
                    Icon(Icons.event_busy,
                        size: 48, color: Colors.grey.shade300),
                    const SizedBox(height: 12),
                    Text(
                      'No schedule for this day',
                      style: TextStyle(
                          fontSize: 16, color: Colors.grey.shade500),
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ── Card builders ─────────────────────────────────

  Widget _buildOneTimeEventCard(OneTimeEvent event) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.purple.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.purple.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.event_available,
                  color: Colors.purple, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.purple,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'EVENT',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.purple),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.access_time,
                          size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        '${event.startTime} - ${event.endTime}',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 13),
                      ),
                    ],
                  ),
                  if (event.description != null &&
                      event.description!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      event.description!,
                      style: TextStyle(
                          color: Colors.grey.shade600, fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRecurringEventCard(RecurringEvent event) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: Colors.blue.shade50,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.blue.shade100),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8)),
              child:
              const Icon(Icons.church, color: Colors.blue, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.blueAccent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.access_time,
                          size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Text(
                        '${event.startTime} - ${event.endTime}',
                        style: const TextStyle(
                            color: Colors.grey, fontSize: 13),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          event.repeatPattern,
                          style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue),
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
    );
  }
}

// ─────────────────────── Models ───────────────────────────────

class RecurringEvent {
  final String id;
  final String title;
  final String startTime;
  final String endTime;
  final String dayOfWeek;
  final String repeatPattern;

  RecurringEvent({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.dayOfWeek,
    required this.repeatPattern,
  });

  factory RecurringEvent.fromJson(Map<String, dynamic> json) => RecurringEvent(
    id: json['id'],
    title: json['title'],
    startTime: json['start_time'],
    endTime: json['end_time'],
    dayOfWeek: json['day_of_week'],
    repeatPattern: json['repeat_pattern'],
  );
}

class OneTimeEvent {
  final String id;
  final String title;
  final String? description;
  final String eventDate;
  final String startTime;
  final String endTime;

  OneTimeEvent({
    required this.id,
    required this.title,
    this.description,
    required this.eventDate,
    required this.startTime,
    required this.endTime,
  });

  factory OneTimeEvent.fromJson(Map<String, dynamic> json) => OneTimeEvent(
    id: json['id'],
    title: json['title'],
    description: json['description'] as String?,
    eventDate: json['event_date'],
    startTime: json['start_time'],
    endTime: json['end_time'],
  );
}