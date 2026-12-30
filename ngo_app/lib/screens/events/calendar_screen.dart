import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../../config/theme.dart';
import '../../models/event.dart';
import '../../models/enums.dart';
import '../../services/auth_service.dart';
import '../../services/event_service.dart';
import '../../utils/error_utils.dart';
import '../../widgets/scale_tap_wrapper.dart';

/// Calendar screen showing all events across projects.
/// Viewers see permitted fields via `get_viewer_events()` without admin actions.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  Map<DateTime, List<Event>> _eventMap = {};
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final firstDay = DateTime(_focusedDay.year, _focusedDay.month - 1, 1);
      final lastDay = DateTime(_focusedDay.year, _focusedDay.month + 2, 0);

      final isAdmin = await ref.read(isAdminProvider.future);
      final service = ref.read(eventServiceProvider);
      final map = await service.getEventsForCalendar(
        firstDay,
        lastDay,
        isAdmin: isAdmin,
      );

      if (mounted) {
        setState(() {
          _eventMap = map;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = ErrorUtils.friendlyMessage(e);
          _isLoading = false;
        });
      }
    }
  }

  List<Event> _getEventsForDay(DateTime day) {
    final key = DateTime(day.year, day.month, day.day);
    return _eventMap[key] ?? [];
  }

  @override
  Widget build(BuildContext context) {
    final selectedEvents = _getEventsForDay(_selectedDay);
    final primary = Theme.of(context).colorScheme.primary;
    final isAdmin = ref.watch(isAdminProvider).value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.today),
            tooltip: 'Today',
            onPressed: () {
              setState(() {
                _focusedDay = DateTime.now();
                _selectedDay = DateTime.now();
              });
              _loadEvents();
            },
          ),
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Add Event',
              onPressed: () async {
                await context.push('/events/add');
                if (mounted) _loadEvents();
              },
            ),
        ],
      ),
      body: Column(
        children: [
          // ─── Calendar Widget ────────────────────────────────
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: AppTheme.adaptiveCardDecoration(
              context,
              radius: AppTheme.radiusLarge,
            ),
            child: TableCalendar<Event>(
              firstDay: DateTime(2020),
              lastDay: DateTime(2030),
              focusedDay: _focusedDay,
              calendarFormat: _calendarFormat,
              selectedDayPredicate: (day) => isSameDay(day, _selectedDay),
              eventLoader: _getEventsForDay,
              startingDayOfWeek: StartingDayOfWeek.monday,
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
                _loadEvents();
              },
              calendarStyle: CalendarStyle(
                outsideDaysVisible: false,
                todayDecoration: BoxDecoration(
                  color: AppTheme.secondaryColor.withValues(alpha: 0.25),
                  shape: BoxShape.circle,
                ),
                todayTextStyle: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.secondaryDark,
                ),
                selectedDecoration: BoxDecoration(
                  color: primary,
                  shape: BoxShape.circle,
                ),
                selectedTextStyle: GoogleFonts.inter(
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                defaultTextStyle: GoogleFonts.inter(
                  fontWeight: FontWeight.w500,
                  color: AppTheme.dynamicTextPrimary(context),
                ),
                weekendTextStyle: GoogleFonts.inter(
                  fontWeight: FontWeight.w500,
                  color: AppTheme.errorColor,
                ),
                markerDecoration: const BoxDecoration(
                  color: AppTheme.infoAccent,
                  shape: BoxShape.circle,
                ),
                markersMaxCount: 3,
                markerSize: 6,
                markerMargin: const EdgeInsets.symmetric(horizontal: 1.5),
              ),
              headerStyle: HeaderStyle(
                titleCentered: true,
                formatButtonVisible: true,
                formatButtonDecoration: BoxDecoration(
                  border: Border.all(color: primary),
                  borderRadius: BorderRadius.circular(AppTheme.radiusSmall),
                ),
                formatButtonTextStyle: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: primary,
                ),
                titleTextStyle: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.dynamicTextPrimary(context),
                ),
                leftChevronIcon: Icon(Icons.chevron_left, color: primary),
                rightChevronIcon: Icon(Icons.chevron_right, color: primary),
              ),
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.dynamicTextSecondary(context),
                ),
                weekendStyle: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.dynamicError(context),
                ),
              ),
            ),
          ),

          // ─── Selected Day Info ─────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 20,
                  decoration: BoxDecoration(
                    color: primary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    DateFormat('EEEE, MMMM d, yyyy').format(_selectedDay),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: selectedEvents.isEmpty
                        ? AppTheme.dynamicTextHint(context).withValues(alpha: 0.15)
                        : AppTheme.dynamicInfoAccent(context)
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(AppTheme.radiusMedium),
                  ),
                  child: Text(
                    '${selectedEvents.length} event${selectedEvents.length == 1 ? '' : 's'}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selectedEvents.isEmpty
                          ? AppTheme.dynamicTextHint(context)
                          : AppTheme.dynamicInfoAccent(context),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ─── Events List ───────────────────────────────────
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _error!,
                              style: const TextStyle(color: AppTheme.errorColor),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: _loadEvents,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Retry'),
                            ),
                          ],
                        ),
                      )
                    : selectedEvents.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: selectedEvents.length,
                            itemBuilder: (context, index) =>
                                _buildEventTile(selectedEvents[index]),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.event_available_outlined,
            size: 40,
            color: AppTheme.dynamicTextHint(context),
          ),
          const SizedBox(height: 8),
          Text(
            'No events on this day',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.dynamicTextSecondary(context),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventTile(Event event) {
    final status = event.effectiveStatus;
    final statusColor = status == EventStatus.upcoming
        ? AppTheme.dynamicPrimary(context)
        : AppTheme.dynamicTertiary(context);
    final hasName = event.name != null && event.name!.trim().isNotEmpty;
    final titleText = hasName
        ? (event.projectName != null && event.projectName!.isNotEmpty
            ? '${event.projectName} — ${event.name!.trim()}'
            : event.name!.trim())
        : (event.projectName ?? event.displayTitle);

    return ScaleTapWrapper(
      onTap: () async {
        await context.push('/events/${event.id}');
        if (mounted) _loadEvents();
      },
      pressedScale: 0.98,
      enableHaptics: false,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: AppTheme.adaptiveCardDecoration(
          context,
          radius: AppTheme.radiusMedium,
        ),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 44,
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titleText,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      if (event.location != null && event.location!.isNotEmpty) ...[
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: AppTheme.dynamicTextHint(context),
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            event.location!,
                            style: Theme.of(context).textTheme.bodySmall,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      if (event.beneficiaryCount > 0)
                        Text(
                          '${event.beneficiaryCount} served',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.dynamicInfoAccent(context),
                          ),
                        ),
                    ],
                  ),
                  if (event.publicDonorNames.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.volunteer_activism_outlined,
                          size: 13,
                          color: AppTheme.dynamicTertiary(context),
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            'Donors: ${event.publicDonorNames.join(', ')}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.dynamicTextSecondary(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}
