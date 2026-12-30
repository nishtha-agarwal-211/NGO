import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/event.dart';
import '../models/project.dart';
import '../models/event_volunteer.dart';
import '../models/donation.dart';
import '../config/constants.dart';
import 'auth_service.dart';

/// Service for event CRUD, volunteer hours, event donations,
/// expenses, admin-only donor spreadsheet links, and recurring event generation (PRD v2.0).
class EventService {
  final SupabaseClient _client;

  EventService(this._client);

  // ─── Events CRUD ──────────────────────────────────────────────

  static const String _adminEventSelect =
      '*, project(name, status), donation(show_donor_publicly, deleted_at, donor(name, deleted_at))';

  /// Fetch all events (admin: `public.event`, viewer: `get_viewer_events()`).
  Future<List<Event>> getEvents({
    String? projectId,
    DateTime? fromDate,
    DateTime? toDate,
    bool isAdmin = true,
  }) async {
    if (!isAdmin) {
      final response = await _client.rpc('get_viewer_events');
      var events = (response as List)
          .map((json) => Event.fromViewerJson(json as Map<String, dynamic>))
          .toList();
      if (projectId != null) {
        events = events.where((e) => e.projectId == projectId).toList();
      }
      if (fromDate != null) {
        final from = DateTime(fromDate.year, fromDate.month, fromDate.day);
        events =
            events.where((e) => !e.effectiveEndDate.isBefore(from)).toList();
      }
      if (toDate != null) {
        final to = DateTime(toDate.year, toDate.month, toDate.day);
        events = events.where((e) => !e.eventDate.isAfter(to)).toList();
      }
      return events;
    }

    var query = _client
        .from(AppConstants.eventTable)
        .select(_adminEventSelect)
        .isFilter('deleted_at', null);

    if (projectId != null) {
      query = query.eq('project_id', projectId);
    }
    if (fromDate != null) {
      final fromStr = fromDate.toIso8601String().split('T').first;
      query = query.or(
        'end_date.gte.$fromStr,and(end_date.is.null,event_date.gte.$fromStr)',
      );
    }
    if (toDate != null) {
      query = query.lte('event_date', toDate.toIso8601String().split('T').first);
    }

    final response = await query.order('event_date', ascending: false);
    return (response as List)
        .map((json) => Event.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Fetch a single event by ID (admin: `public.event`, viewer: `get_viewer_events()`).
  Future<Event?> getEventById(String id, {bool isAdmin = true}) async {
    if (!isAdmin) {
      final response = await _client.rpc('get_viewer_events');
      for (final row in (response as List)) {
        final event = Event.fromViewerJson(row as Map<String, dynamic>);
        if (event.id == id) return event;
      }
      return null;
    }

    final response = await _client
        .from(AppConstants.eventTable)
        .select(_adminEventSelect)
        .eq('id', id)
        .isFilter('deleted_at', null)
        .maybeSingle();

    if (response == null) return null;
    return Event.fromJson(response);
  }

  /// Create a new event (admin-only).
  Future<Event> createEvent(Event event) async {
    final payload = {
      ...event.toJson(),
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.eventTable)
        .insert(payload)
        .select('*, project(name)')
        .single();

    return Event.fromJson(response);
  }

  /// Update an existing event (admin-only).
  Future<Event> updateEvent(Event event) async {
    final response = await _client
        .from(AppConstants.eventTable)
        .update(event.toJson())
        .eq('id', event.id)
        .isFilter('deleted_at', null)
        .select('*, project(name)')
        .single();

    return Event.fromJson(response);
  }

  /// Soft-delete an event (admin-only).
  Future<void> deleteEvent(String id) async {
    await _client
        .from(AppConstants.eventTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  /// Get upcoming events (today IST and future).
  Future<List<Event>> getUpcomingEvents({
    int limit = 10,
    bool isAdmin = true,
  }) async {
    final todayIstStr = Event.todayIst.toIso8601String().split('T').first;

    if (!isAdmin) {
      final response = await _client.rpc('get_viewer_events');
      final events = (response as List)
          .map((json) => Event.fromViewerJson(json as Map<String, dynamic>))
          .where((e) => e.isUpcoming)
          .toList()
        ..sort((a, b) => a.eventDate.compareTo(b.eventDate));
      return events.take(limit).toList();
    }

    final response = await _client
        .from(AppConstants.eventTable)
        .select(
            '*, project!inner(name, status), donation(show_donor_publicly, deleted_at, donor(name, deleted_at))')
        .or(
          'end_date.gte.$todayIstStr,and(end_date.is.null,event_date.gte.$todayIstStr)',
        )
        .neq('project.status', 'completed')
        .isFilter('deleted_at', null)
        .isFilter('project.deleted_at', null)
        .order('event_date', ascending: true)
        .limit(limit);

    return (response as List)
        .map((json) => Event.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Get events for a date range (calendar view).
  Future<Map<DateTime, List<Event>>> getEventsForCalendar(
    DateTime firstDay,
    DateTime lastDay, {
    bool isAdmin = true,
  }) async {
    final events = await getEvents(
      fromDate: firstDay,
      toDate: lastDay,
      isAdmin: isAdmin,
    );

    final rangeStart = DateTime(firstDay.year, firstDay.month, firstDay.day);
    final rangeEnd = DateTime(lastDay.year, lastDay.month, lastDay.day);
    final map = <DateTime, List<Event>>{};

    for (final event in events) {
      final eventStart = DateTime(
        event.eventDate.year,
        event.eventDate.month,
        event.eventDate.day,
      );
      final eventEnd = event.effectiveEndDate;
      var cursor = eventStart.isBefore(rangeStart) ? rangeStart : eventStart;
      final limitDay = eventEnd.isAfter(rangeEnd) ? rangeEnd : eventEnd;

      while (!cursor.isAfter(limitDay)) {
        map.putIfAbsent(cursor, () => []).add(event);
        cursor = cursor.add(const Duration(days: 1));
      }
    }
    return map;
  }

  // ─── Volunteers (admin-only) ──────────────────────────────────

  /// Get volunteers for an event.
  Future<List<EventVolunteer>> getEventVolunteers(String eventId) async {
    final response = await _client
        .from(AppConstants.eventVolunteerTable)
        .select('*, member(name)')
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: true);

    return (response as List)
        .map((json) => EventVolunteer.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Add a member volunteer to an event with hours and optional role.
  Future<EventVolunteer> addMemberVolunteer(
    String eventId,
    String memberId, {
    double hours = 0,
    String? role,
  }) async {
    final payload = {
      'event_id': eventId,
      'member_id': memberId,
      'hours': hours,
      'role': role,
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.eventVolunteerTable)
        .insert(payload)
        .select('*, member(name)')
        .single();
    return EventVolunteer.fromJson(response);
  }

  /// Update a volunteer's hours or role.
  Future<EventVolunteer> updateVolunteer(
    String volunteerId, {
    required double hours,
    String? role,
  }) async {
    final response = await _client
        .from(AppConstants.eventVolunteerTable)
        .update({'hours': hours, 'role': role})
        .eq('id', volunteerId)
        .isFilter('deleted_at', null)
        .select('*, member(name)')
        .single();
    return EventVolunteer.fromJson(response);
  }

  /// Soft-delete a volunteer from an event.
  Future<void> removeVolunteer(String volunteerId) async {
    await _client
        .from(AppConstants.eventVolunteerTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', volunteerId);
  }

  // ─── Donations (event-scoped, admin-only) ─────────────────────

  /// Get donations for an event.
  Future<List<Donation>> getEventDonations(String eventId) async {
    final response = await _client
        .from(AppConstants.donationTable)
        .select('*, donor(name), project(name), event(name, event_date, location)')
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((json) => Donation.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Log a donation for an event.
  Future<Donation> logEventDonation(Donation donation) async {
    final payload = {
      ...donation.toJson(),
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.donationTable)
        .insert(payload)
        .select('*, donor(name), project(name), event(name, event_date, location)')
        .single();

    return Donation.fromJson(response);
  }

  /// Toggle whether a donation's donor name is publicly visible on the event/calendar (admin-only).
  Future<Donation> setDonationPublicVisibility(
    String donationId,
    bool showPublicly,
  ) async {
    final response = await _client
        .from(AppConstants.donationTable)
        .update({'show_donor_publicly': showPublicly})
        .eq('id', donationId)
        .isFilter('deleted_at', null)
        .select('*, donor(name), project(name), event(name, event_date, location)')
        .single();

    return Donation.fromJson(response);
  }

  /// Soft-delete a donation.
  Future<void> deleteDonation(String id) async {
    await _client
        .from(AppConstants.donationTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  // ─── Expenses (admin-only) ────────────────────────────────────

  /// Get expenses for an event.
  Future<List<EventExpense>> getEventExpenses(String eventId) async {
    final response = await _client
        .from(AppConstants.expenseTable)
        .select()
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: true);

    return (response as List)
        .map((json) => EventExpense.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Add an expense to an event.
  Future<EventExpense> addExpense(EventExpense expense) async {
    final payload = {
      ...expense.toJson(),
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.expenseTable)
        .insert(payload)
        .select()
        .single();

    return EventExpense.fromJson(response);
  }

  /// Soft-delete an expense.
  Future<void> deleteExpense(String id) async {
    await _client
        .from(AppConstants.expenseTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  // ─── Donor Spreadsheet Links (admin-only, F03) ────────────────

  /// Get saved Google Sheet links for an event.
  Future<List<EventSheet>> getEventSheets(String eventId) async {
    final response = await _client
        .from(AppConstants.eventSheetTable)
        .select()
        .eq('event_id', eventId)
        .isFilter('deleted_at', null)
        .order('created_at', ascending: false);

    return (response as List)
        .map((json) => EventSheet.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  /// Save a Google Sheet link on an event.
  Future<EventSheet> addEventSheet(EventSheet sheet) async {
    final payload = {
      ...sheet.toJson(),
      'created_by': _client.auth.currentUser?.id,
    };
    final response = await _client
        .from(AppConstants.eventSheetTable)
        .insert(payload)
        .select()
        .single();

    return EventSheet.fromJson(response);
  }

  /// Soft-delete a saved Google Sheet link.
  Future<void> deleteEventSheet(String id) async {
    await _client
        .from(AppConstants.eventSheetTable)
        .update({'deleted_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id);
  }

  // ─── Weekly Event Auto-generation ─────────────────────────────

  /// Generate upcoming weekly events for a recurring project whose `recurrence_rule`
  /// specifies a weekday (e.g. "Every Wednesday").
  Future<int> generateRecurringEvents(
    String projectId, {
    int weeksAhead = 4,
  }) async {
    final projectRow = await _client
        .from(AppConstants.projectTable)
        .select()
        .eq('id', projectId)
        .isFilter('deleted_at', null)
        .single();

    final project = Project.fromJson(projectRow);
    final dayOfWeek = project.recurrenceDayOfWeek;
    if (dayOfWeek == null) return 0;

    final today = Event.todayIst;
    final endDate = today.add(Duration(days: weeksAhead * 7));

    final existingResponse = await _client
        .from(AppConstants.eventTable)
        .select('event_date')
        .eq('project_id', projectId)
        .isFilter('deleted_at', null)
        .gte('event_date', today.toIso8601String().split('T').first)
        .lte('event_date', endDate.toIso8601String().split('T').first);

    final existingDates = (existingResponse as List)
        .map((e) => e['event_date'] as String)
        .toSet();

    final targetDates = <DateTime>[];
    var cursor = today;
    while (cursor.weekday % 7 != dayOfWeek) {
      cursor = cursor.add(const Duration(days: 1));
    }

    for (var i = 0; i < weeksAhead; i++) {
      targetDates.add(cursor);
      cursor = cursor.add(const Duration(days: 7));
    }

    final datesToCreate = targetDates.where((d) {
      final dateStr = d.toIso8601String().split('T').first;
      return !existingDates.contains(dateStr);
    }).toList();

    if (datesToCreate.isEmpty) return 0;

    final userId = _client.auth.currentUser?.id;
    final inserts = datesToCreate.map((date) {
      return {
        'project_id': projectId,
        'event_date': date.toIso8601String().split('T').first,
        'beneficiary_count': 0,
        'created_by': userId,
      };
    }).toList();

    await _client.from(AppConstants.eventTable).insert(inserts);
    return datesToCreate.length;
  }
}

// ─── Riverpod Providers ─────────────────────────────────────────

final eventServiceProvider = Provider<EventService>((ref) {
  return EventService(ref.watch(supabaseClientProvider));
});

final eventDetailProvider =
    FutureProvider.family<Event?, String>((ref, eventId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref.watch(eventServiceProvider).getEventById(eventId, isAdmin: isAdmin);
});

final upcomingEventsProvider = FutureProvider<List<Event>>((ref) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref.watch(eventServiceProvider).getUpcomingEvents(isAdmin: isAdmin);
});

final eventVolunteersProvider =
    FutureProvider.family<List<EventVolunteer>, String>((ref, eventId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  if (!isAdmin) return [];
  return ref.watch(eventServiceProvider).getEventVolunteers(eventId);
});

final eventDonationsProvider =
    FutureProvider.family<List<Donation>, String>((ref, eventId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  if (!isAdmin) return [];
  return ref.watch(eventServiceProvider).getEventDonations(eventId);
});

final eventExpensesProvider =
    FutureProvider.family<List<EventExpense>, String>((ref, eventId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  if (!isAdmin) return [];
  return ref.watch(eventServiceProvider).getEventExpenses(eventId);
});

final eventSheetsProvider =
    FutureProvider.family<List<EventSheet>, String>((ref, eventId) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  if (!isAdmin) return [];
  return ref.watch(eventServiceProvider).getEventSheets(eventId);
});

class EventListParams {
  final String? projectId;
  final DateTime? fromDate;
  final DateTime? toDate;

  const EventListParams({
    this.projectId,
    this.fromDate,
    this.toDate,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EventListParams &&
          runtimeType == other.runtimeType &&
          projectId == other.projectId &&
          fromDate == other.fromDate &&
          toDate == other.toDate;

  @override
  int get hashCode => Object.hash(projectId, fromDate, toDate);
}

final eventListProvider =
    FutureProvider.family<List<Event>, EventListParams>((ref, params) async {
  final isAdmin = await ref.watch(isAdminProvider.future);
  return ref.watch(eventServiceProvider).getEvents(
        projectId: params.projectId,
        fromDate: params.fromDate,
        toDate: params.toDate,
        isAdmin: isAdmin,
      );
});
