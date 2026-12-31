import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:unisphere/app/frame/app_frame.dart';
import 'package:unisphere/app/theme/app_colors.dart';
import 'package:unisphere/app/theme/app_spacing.dart';
import 'package:unisphere/core/constants/app_routes.dart';
import 'package:unisphere/core/utils/date_time_formatter.dart';
import 'package:unisphere/core/utils/ui_feedback.dart';
import 'package:unisphere/core/utils/validators.dart';
import 'package:unisphere/core/widgets/adaptive_sheet.dart';
import 'package:unisphere/core/widgets/unisphere_button.dart';
import 'package:unisphere/core/widgets/unisphere_card.dart';
import 'package:unisphere/core/widgets/unisphere_empty_state.dart';
import 'package:unisphere/core/widgets/unisphere_error_state.dart';
import 'package:unisphere/core/widgets/unisphere_text_field.dart';
import 'package:unisphere/features/community/presentation/providers/community_providers.dart';
import 'package:unisphere/features/share/share_sheet.dart';
import 'package:unisphere/features/social/domain/social_entities.dart';
import 'package:unisphere/features/social/presentation/providers/social_providers.dart';
import 'package:unisphere/features/social/presentation/widgets/sample_campus_controls.dart';
import 'package:unisphere/shared/models/social_models.dart';
import 'package:unisphere/shared/widgets/moderation_sheets.dart';
import 'package:unisphere/shared/widgets/person_avatar.dart';

/// What is happening on campus, grouped by day.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  EventCategory? _category;
  bool _onlyMine = false;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<CampusEventEntity>> value = ref.watch(eventsProvider);
    final String me = ref.watch(communityRepositoryProvider).activeUserId;
    final DateTime now = DateTime.now();
    final List<CampusEventEntity> upcoming =
        (value.value ?? const <CampusEventEntity>[])
            .where((CampusEventEntity e) => !e.isOver(now))
            .toList();
    final List<CampusEventEntity> shown = upcoming
        .where(
          (CampusEventEntity e) =>
              (_category == null || e.category == _category) &&
              (!_onlyMine || e.rsvpOf(me) != null),
        )
        .toList();
    final TextTheme text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: appBarFallbackLeading(context, AppRoutes.community),
        title: const Text('Events'),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: () => showEventComposer(context),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('New event'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(eventsProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 40),
                children: <Widget>[
                  if (upcoming.isNotEmpty)
                    Wrap(
                      spacing: 6,
                      children: <Widget>[
                        FilterChip(
                          label: const Text('My plans'),
                          selected: _onlyMine,
                          onSelected: (bool v) => setState(() => _onlyMine = v),
                        ),
                        for (final EventCategory c in EventCategory.values)
                          ChoiceChip(
                            showCheckmark: false,
                            label: Text(c.label),
                            selected: _category == c,
                            onSelected: (bool on) =>
                                setState(() => _category = on ? c : null),
                          ),
                      ],
                    ),
                  if (shown.isEmpty)
                    value.isLoading && !value.hasValue
                        ? const Padding(
                            padding: EdgeInsets.all(AppSpacing.xxl),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        : upcoming.isNotEmpty
                        ? const UniSphereEmptyState(
                            icon: Icons.event_busy_outlined,
                            title: 'Nothing matches these filters',
                            description: 'Clear one to see more events.',
                          )
                        : Column(
                            children: <Widget>[
                              UniSphereEmptyState(
                                icon: Icons.event_outlined,
                                title: 'Nothing planned yet',
                                description:
                                    'Host a study session, a match or a movie night.',
                                actionLabel: 'Plan an event',
                                onAction: () => showEventComposer(context),
                              ),
                              const LoadSampleCampusButton(),
                            ],
                          ),
                  for (int i = 0; i < shown.length; i++) ...<Widget>[
                    if (i == 0 ||
                        !DateUtils.isSameDay(
                          shown[i - 1].startsAt,
                          shown[i].startsAt,
                        ))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                        child: Text(
                          DateTimeFormatter.dayLabel(shown[i].startsAt),
                          style: text.titleLarge,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _EventCard(shown[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tear-off calendar leaf.
class _DateLeaf extends StatelessWidget {
  const _DateLeaf(this.date);

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainerHighest,
          child: SizedBox(
            width: 52,
            child: Column(
              children: <Widget>[
                Container(
                  width: double.infinity,
                  color: AppColors.marker,
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    DateFormat('MMM').format(date),
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: AppColors.onMarker,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    '${date.day}',
                    textScaler: TextScaler.noScaling,
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _attendance(CampusEventEntity e) {
  final int going = e.countOf(RsvpStatus.going);
  final int interested = e.countOf(RsvpStatus.interested);
  return <String>[
    if (going > 0) '$going going',
    if (interested > 0) '$interested interested',
    if (going + interested == 0) 'Be the first to join',
  ].join(' · ');
}

class _EventCard extends StatelessWidget {
  const _EventCard(this.event);

  final CampusEventEntity event;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final bool now = event.startsAt.isBefore(DateTime.now());
    return UniSphereCard(
      onTap: () => context.push(AppRoutes.eventPath(event.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _DateLeaf(event.startsAt),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(event.title, style: text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${now ? 'Happening now' : DateTimeFormatter.formatTime(event.startsAt)} · ${event.location}',
                      style: text.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(_attendance(event), style: text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _RsvpButtons(event),
        ],
      ),
    );
  }
}

class _RsvpButtons extends ConsumerWidget {
  const _RsvpButtons(this.event);

  final CampusEventEntity event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final RsvpStatus? mine = event.rsvpOf(
      ref.watch(communityRepositoryProvider).activeUserId,
    );
    return Wrap(
      spacing: 8,
      children: <Widget>[
        for (final RsvpStatus s in RsvpStatus.values)
          ChoiceChip(
            label: Text(s.label),
            selected: mine == s,
            onSelected: (_) => guardUi(
              context,
              () => ref.read(eventsProvider.notifier).rsvp(event, s),
            ),
          ),
      ],
    );
  }
}

class EventDetailScreen extends ConsumerWidget {
  const EventDetailScreen({required this.eventId, super.key});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<CampusEventEntity>> value = ref.watch(eventsProvider);
    final CampusEventEntity? event =
        (value.value ?? const <CampusEventEntity>[])
            .where((CampusEventEntity e) => e.id == eventId)
            .firstOrNull;
    final Widget? leading = appBarFallbackLeading(context, AppRoutes.events);
    if (event == null) {
      return Scaffold(
        appBar: AppBar(leading: leading, title: const Text('Event')),
        body: value.isLoading
            ? const Center(child: CircularProgressIndicator())
            : UniSphereErrorState(
                title: 'This event is not available',
                message: 'It may have been cancelled.',
                retryLabel: 'Back to events',
                onRetry: () => context.go(AppRoutes.events),
              ),
      );
    }

    final TextTheme text = Theme.of(context).textTheme;
    final bool mine =
        event.organizerId ==
        ref.watch(communityRepositoryProvider).activeUserId;
    final String when = DateUtils.isSameDay(event.startsAt, event.endsAt)
        ? '${DateTimeFormatter.formatFullDate(event.startsAt)}\n${DateTimeFormatter.formatTime(event.startsAt)} to ${DateTimeFormatter.formatTime(event.endsAt)}'
        : '${DateTimeFormatter.formatShortDateTime(event.startsAt)} to ${DateTimeFormatter.formatShortDateTime(event.endsAt)}';

    Widget fact(IconData icon, String label) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: text.bodyLarge)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        leading: leading,
        title: const Text('Event'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Share event',
            onPressed: () => showShareSheet(
              context,
              ShareContent(
                title: event.title,
                text:
                    '${event.title}\n${DateTimeFormatter.formatShortDateTime(event.startsAt)}, ${event.location}',
                route: AppRoutes.eventPath(event.id),
              ),
            ),
            icon: const Icon(Icons.send_outlined),
          ),
          IconButton(
            tooltip: mine ? 'Cancel event' : 'Report event',
            onPressed: () => mine
                ? _cancel(context, ref, event)
                : ModerationSheets.showReportSheet(
                    context,
                    ref,
                    targetType: ReportTargetType.event,
                    targetId: event.id,
                    targetLabel: event.title,
                  ),
            icon: Icon(
              mine ? Icons.delete_outline_rounded : Icons.flag_outlined,
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _DateLeaf(event.startsAt),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(event.title, style: text.headlineMedium),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                fact(Icons.schedule_rounded, when),
                fact(Icons.place_outlined, event.location),
                fact(event.category.icon, event.category.label),
                const SizedBox(height: AppSpacing.lg),
                if (event.isOver(DateTime.now()))
                  Text('This event has ended.', style: text.titleSmall)
                else
                  _RsvpButtons(event),
                const SizedBox(height: 6),
                Text(_attendance(event), style: text.bodySmall),
                if (event.description.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.lg),
                  Text(event.description, style: text.bodyLarge),
                ],
                const SizedBox(height: AppSpacing.lg),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: PersonAvatar(
                    userId: event.organizerId,
                    name: event.organizerName,
                  ),
                  title: Text(event.organizerName),
                  subtitle: const Text('Organizer'),
                  onTap: () =>
                      context.push(AppRoutes.personPath(event.organizerId)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    CampusEventEntity event,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: const Text('Cancel this event?'),
        content: const Text('It disappears for everyone who planned to come.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(d).pop(false),
            child: const Text('Keep event'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(d).pop(true),
            child: const Text('Cancel event'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    final GoRouter router = GoRouter.of(context);
    if (await guardUi(
      context,
      () => ref.read(eventsProvider.notifier).remove(event.id),
      success: 'Event cancelled',
    )) {
      router.go(AppRoutes.events);
    }
  }
}

Future<void> showEventComposer(BuildContext context) =>
    showAdaptiveSheet<void>(context, builder: (_) => const _EventComposer());

class _EventComposer extends ConsumerStatefulWidget {
  const _EventComposer();

  @override
  ConsumerState<_EventComposer> createState() => _EventComposerState();
}

class _EventComposerState extends ConsumerState<_EventComposer> {
  static const Map<int, String> _lengths = <int, String>{
    30: '30 min',
    60: '1 hour',
    120: '2 hours',
    180: '3 hours',
    480: 'All day',
  };

  final GlobalKey<FormState> _form = GlobalKey<FormState>();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _location = TextEditingController();
  final TextEditingController _description = TextEditingController();
  EventCategory _category = EventCategory.academic;
  late DateTime _startsAt;
  int _minutes = 60;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final DateTime n = DateTime.now();
    _startsAt = DateTime(n.year, n.month, n.day + 1, 17);
  }

  @override
  void dispose() {
    _title.dispose();
    _location.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _startsAt,
      firstDate: now,
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (d != null && mounted) {
      setState(
        () => _startsAt = DateTime(
          d.year,
          d.month,
          d.day,
          _startsAt.hour,
          _startsAt.minute,
        ),
      );
    }
  }

  Future<void> _pickTime() async {
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startsAt),
    );
    if (t != null && mounted) {
      setState(
        () => _startsAt = DateTime(
          _startsAt.year,
          _startsAt.month,
          _startsAt.day,
          t.hour,
          t.minute,
        ),
      );
    }
  }

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) {
      return;
    }
    if (_startsAt.isBefore(DateTime.now())) {
      showMessage(context, 'Pick a start time in the future');
      return;
    }
    setState(() => _busy = true);
    final bool done = await guardUi(
      context,
      () => ref.read(eventsProvider.notifier).create(
            title: _title.text,
            description: _description.text,
            location: _location.text,
            category: _category,
            startsAt: _startsAt,
            endsAt: _startsAt.add(Duration(minutes: _minutes)),
          ),
      success: 'Event published',
    );
    if (!mounted) {
      return;
    }
    if (done) {
      Navigator.of(context).pop();
    } else {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: SheetBody(
        title: 'New event',
        children: <Widget>[
          UniSphereTextField(
            label: 'Title',
            controller: _title,
            hintText: 'Open mic night',
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Title',
              minLength: 3,
              maxLength: 120,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereTextField(
            label: 'Where',
            controller: _location,
            hintText: 'Student union, room 204',
            validator: (String? v) => Validators.requiredText(
              v,
              fieldName: 'Place',
              maxLength: 160,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event_outlined, size: 18),
                label: Text(DateFormat('EEE, MMM d').format(_startsAt)),
              ),
              OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: Text(DateTimeFormatter.formatTime(_startsAt)),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final MapEntry<int, String> l in _lengths.entries)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(l.value),
                  selected: _minutes == l.key,
                  onSelected: (_) => setState(() => _minutes = l.key),
                ),
            ],
          ),
          const Divider(height: AppSpacing.xl),
          Wrap(
            spacing: 6,
            children: <Widget>[
              for (final EventCategory c in EventCategory.values)
                ChoiceChip(
                  showCheckmark: false,
                  avatar: Icon(c.icon, size: 16),
                  label: Text(c.label),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereTextField(
            label: 'Details (optional)',
            controller: _description,
            hintText: 'What to bring, who it is for',
            maxLines: 3,
            validator: (String? v) => Validators.optionalMaxLength(
              v,
              fieldName: 'Details',
              maxLength: 2000,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          UniSphereButton(
            label: 'Publish event',
            expand: true,
            isLoading: _busy,
            onPressed: _create,
          ),
        ],
      ),
    );
  }
}
