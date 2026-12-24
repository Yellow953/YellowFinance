import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../shared/widgets/motion.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../core/utils/safe_insets.dart';
import '../../../data/models/todo_model.dart';
import '../../../shared/widgets/app_bottom_sheet.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/nav_bar.dart';
import '../../../shared/widgets/sync_dot.dart';
import '../controllers/todo_controller.dart';

const _kRecurrenceOptions = [
  (Recurrence.none, 'None'),
  (Recurrence.daily, 'Daily'),
  (Recurrence.weekly, 'Weekly'),
  (Recurrence.monthly, 'Monthly'),
];

/// Tasks / to-do screen.
class TodosView extends StatefulWidget {
  const TodosView({super.key});

  @override
  State<TodosView> createState() => _TodosViewState();
}

class _TodosViewState extends State<TodosView> {
  late final TodoController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = Get.find<TodoController>();
    if (Get.arguments == 'add') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showAddSheet(context, _ctrl);
      });
    }
  }

  @override
  void dispose() {
    // The controller outlives this screen; the next visit starts fresh.
    // Deferred, as state can't change while the tree is being torn down.
    scheduleMicrotask(_ctrl.resetView);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _ctrl;

    return Scaffold(
      backgroundColor: AppColors.dark,
      extendBody: true,
      bottomNavigationBar: AppNavBar(
        currentIndex: 1,
        onTap: (i) {
          if (i != 1) Get.offNamed(AppNavBar.routes[i]);
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.dark,
        foregroundColor: AppColors.surface,
        elevation: 2,
        shape: const StadiumBorder(),
        onPressed: () => _showAddSheet(context, ctrl),
        icon: const Icon(Icons.add_rounded, color: AppColors.primary),
        label: const Text('New task',
            style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Dark header ───────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _todayLabel(),
                              style: const TextStyle(
                                  fontSize: 13, color: AppColors.textMuted),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Tasks',
                              style: TextStyle(
                                fontSize: 30,
                                fontWeight: FontWeight.w700,
                                color: AppColors.surface,
                                letterSpacing: -0.8,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _ViewModeToggle(ctrl: ctrl),
                    ],
                  ),
                  // Today's progress and filters — list mode only
                  Obx(() {
                    if (ctrl.viewMode.value != 'list') {
                      return const SizedBox.shrink();
                    }
                    return Column(
                      children: [
                        const SizedBox(height: 18),
                        _TodayCard(todos: ctrl.todos.toList()),
                        _FilterBar(
                          selected: ctrl.filter.value,
                          counts: {
                            for (final f in TodoController.filters)
                              f: ctrl.todosFor(f).length,
                          },
                          onChanged: (f) => ctrl.filter.value = f,
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ),

            // ── White card ────────────────────────────────────────────
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(28)),
                ),
                child: Obx(() {
                  if (ctrl.isLoading.value) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.primary),
                    );
                  }
                  if (ctrl.viewMode.value == 'calendar') {
                    return _CalendarView(
                      ctrl: ctrl,
                      onEdit: (todo) => _showEditSheet(context, todo),
                    );
                  }
                  final items = ctrl.filteredTodos;
                  if (items.isEmpty) {
                    return _EmptyList(done: ctrl.filter.value == 'Done');
                  }
                  // A heading (String) followed by its tasks, for each group.
                  final entries = _grouped(items);
                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: ctrl.refresh,
                    child: ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                          20, 20, 20, 110 + AppNavBar.overlap(context)),
                      itemCount: entries.length,
                      // Keeps a row's animation with its task when rows above
                      // it are removed.
                      findChildIndexCallback: (key) {
                        final i =
                            entries.indexWhere((e) => _entryKey(e) == key);
                        return i < 0 ? null : i;
                      },
                      itemBuilder: (_, i) {
                        final entry = entries[i];
                        if (entry is! TodoModel) {
                          return _GroupHeader(
                            key: _entryKey(entry),
                            title: entry as String,
                            count: entries
                                .skip(i + 1)
                                .takeWhile((e) => e is TodoModel)
                                .length,
                          );
                        }
                        return _TodoTile(
                          key: _entryKey(entry),
                          // A dated recurring task just moves to its next date.
                          leavesOnToggle:
                              entry.recurrence == Recurrence.none ||
                                  entry.dueDate == null,
                          todo: entry,
                          onToggle: () => ctrl.toggleComplete(entry.id),
                          onDelete: () => ctrl.deleteTodo(entry.id),
                          onEdit: () => _showEditSheet(context, entry),
                        );
                      },
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddSheet(BuildContext context, TodoController ctrl) {
    showAppSheet(
      context: context,
      builder: (_) => _AddTodoSheet(controller: ctrl),
    );
  }

  void _showEditSheet(BuildContext context, TodoModel todo) {
    showAppSheet(
      context: context,
      builder: (_) => _AddTodoSheet(controller: _ctrl, initialTodo: todo),
    );
  }
}

// ── Grouping ───────────────────────────────────────────────────────────────

/// [items] as a flat list of headings and tasks, earliest due first.
List<Object> _grouped(List<TodoModel> items) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final groups = <String, List<TodoModel>>{
    'Overdue': [],
    'Today': [],
    'Upcoming': [],
    'No date': [],
    'Done': [],
  };
  for (final todo in items) {
    final due = todo.dueDate;
    final String group;
    if (todo.isCompleted) {
      group = 'Done';
    } else if (due == null) {
      group = 'No date';
    } else {
      final day = DateTime(due.year, due.month, due.day);
      group = day.isBefore(today)
          ? 'Overdue'
          : day == today
              ? 'Today'
              : 'Upcoming';
    }
    groups[group]!.add(todo);
  }
  for (final name in ['Overdue', 'Today', 'Upcoming']) {
    groups[name]!.sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }
  return [
    for (final group in groups.entries)
      if (group.value.isNotEmpty) ...[group.key, ...group.value],
  ];
}

Key _entryKey(Object entry) =>
    ValueKey(entry is TodoModel ? entry.id : 'group:$entry');

class _GroupHeader extends StatelessWidget {
  final String title;
  final int count;

  const _GroupHeader({super.key, required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    final overdue = title == 'Overdue';
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 10),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: overdue ? AppColors.danger : AppColors.textPrimary,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Header pieces ──────────────────────────────────────────────────────────

String _todayLabel() {
  const days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
    'Sunday',
  ];
  final now = DateTime.now();
  return '${days[now.weekday - 1]}, ${now.day} ${_kMonthNames[now.month - 1]}';
}

/// How much of today's list is done, as a ring and a sentence.
class _TodayCard extends StatelessWidget {
  final List<TodoModel> todos;

  const _TodayCard({required this.todos});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var total = 0;
    var done = 0;
    var overdue = 0;
    for (final todo in todos) {
      final due = todo.dueDate;
      if (due == null) continue;
      final day = DateTime(due.year, due.month, due.day);
      if (day == today) {
        total++;
        if (todo.isCompleted) done++;
      } else if (day.isBefore(today) && !todo.isCompleted) {
        overdue++;
      }
    }

    // With nothing due there's no progress to measure, and 0% would read as
    // falling behind. Overdue tasks have their own heading in the list.
    if (total == 0) return const SizedBox.shrink();

    final title = done == total
        ? 'All done for today'
        : '$done of $total done today';
    final subtitle = overdue > 0
        ? '$overdue overdue'
        : total > done
            ? '${total - done} to go'
            : 'You are on top of it';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: done / total),
            duration: motion(context, const Duration(milliseconds: 700)),
            curve: Curves.easeOutCubic,
            builder: (_, value, _) => SizedBox(
              width: 52,
              height: 52,
              child: CustomPaint(
                painter: _RingPainter(value),
                child: Center(
                  child: Text(
                    '${(value * 100).round()}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.surface,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        overdue > 0 ? AppColors.danger : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;

  const _RingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(3);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false,
        stroke..color = AppColors.surface.withValues(alpha: 0.12));
    if (progress > 0) {
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false,
          stroke..color = AppColors.primary);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// Segmented filter with a pill that slides to the selection.
class _FilterBar extends StatelessWidget {
  final String selected;
  final Map<String, int> counts;
  final ValueChanged<String> onChanged;

  const _FilterBar({
    required this.selected,
    required this.counts,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    const filters = TodoController.filters;
    final index = filters.indexOf(selected);

    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: Alignment(-1 + 2 * index / (filters.length - 1), 0),
            duration: motion(context, const Duration(milliseconds: 300)),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / filters.length,
              heightFactor: 1,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.all(Radius.circular(17)),
                ),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final f in filters)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(f),
                    behavior: HitTestBehavior.opaque,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            text: f,
                            children: [
                              if (counts[f]! > 0)
                                TextSpan(
                                  text: ' ${counts[f]}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w400),
                                ),
                            ],
                          ),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: f == selected
                                ? AppColors.dark
                                : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  final bool done;

  const _EmptyList({required this.done});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: AppColors.surface,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.done_all_rounded,
                color: AppColors.primary, size: 32),
          ),
          const SizedBox(height: 16),
          Text(
            done ? 'Nothing finished yet' : 'All clear',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            done ? 'Completed tasks land here' : 'Add a task when you need one',
            style: AppTextStyles.bodyMedium,
          ),
        ],
      ),
    );
  }
}

// ── Todo tile ──────────────────────────────────────────────────────────────

class _TodoTile extends StatelessWidget {
  final TodoModel todo;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  /// Whether toggling moves the task out of the list it's shown in.
  final bool leavesOnToggle;

  const _TodoTile({
    super.key,
    this.leavesOnToggle = false,
    required this.todo,
    required this.onToggle,
    required this.onDelete,
    required this.onEdit,
  });

  String? _dueDateLabel() {
    if (todo.dueDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(
        todo.dueDate!.year, todo.dueDate!.month, todo.dueDate!.day);
    final diff = d.difference(today).inDays;

    final hasTime =
        todo.dueDate!.hour != 0 || todo.dueDate!.minute != 0;
    String timeSuffix = '';
    if (hasTime) {
      final h = todo.dueDate!.hour;
      final m = todo.dueDate!.minute.toString().padLeft(2, '0');
      final period = h < 12 ? 'AM' : 'PM';
      final h12 = h % 12 == 0 ? 12 : h % 12;
      timeSuffix = '  $h12:$m $period';
    }

    if (diff == 0) return 'Today$timeSuffix';
    if (diff == 1) return 'Tomorrow$timeSuffix';
    if (diff == -1) return 'Yesterday$timeSuffix';
    if (diff < 0) return '${diff.abs()}d overdue$timeSuffix';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[todo.dueDate!.month - 1]} ${todo.dueDate!.day}$timeSuffix';
  }

  String _recurrenceLabel(Recurrence r) {
    switch (r) {
      case Recurrence.daily:
        return 'Daily';
      case Recurrence.weekly:
        return 'Weekly';
      case Recurrence.monthly:
        return 'Monthly';
      case Recurrence.none:
        return '';
    }
  }

  bool get _isOverdue {
    if (todo.dueDate == null || todo.isCompleted) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = DateTime(
        todo.dueDate!.year, todo.dueDate!.month, todo.dueDate!.day);
    return d.isBefore(today);
  }

  @override
  Widget build(BuildContext context) {
    final label = _dueDateLabel();
    final overdue = _isOverdue;
    final metaColor = overdue
        ? AppColors.danger
        : (label?.startsWith('Today') ?? false)
            ? AppColors.textPrimary
            : AppColors.textMuted;

    return CompletionAnimator(
      completed: todo.isCompleted,
      leaves: leavesOnToggle,
      onToggle: onToggle,
      builder: (context, check, strike, toggle) => SwipeToDelete(
        itemKey: Key(todo.id),
        margin: const EdgeInsets.only(bottom: 10),
  confirm: () => Get.dialog<bool>(
          AlertDialog(
            title: const Text('Delete task?'),
            content: const Text('This action cannot be undone.'),
            actions: [
              TextButton(
                onPressed: () => Get.back(result: false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Get.back(result: true),
                child: const Text('Delete',
                    style: TextStyle(color: AppColors.danger)),
              ),
            ],
          ),
        ),
        onDelete: () => onDelete(),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              // Content — tap to edit
              Expanded(
                child: GestureDetector(
                  onTap: onEdit,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 4, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: CustomPaint(
                                foregroundPainter: StrikePainter(strike),
                                child: Text(
                                  todo.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: -0.2,
                                    color: todo.isCompleted
                                        ? AppColors.textMuted
                                        : AppColors.textPrimary,
                                    decoration: todo.isCompleted
                                        ? TextDecoration.lineThrough
                                        : null,
                                    decorationColor: AppColors.textMuted,
                                  ),
                                ),
                              ),
                            ),
                            SyncDot(pending: todo.pendingSync),
                          ],
                        ),
                        if (todo.note.isNotEmpty) ...[
                          const SizedBox(height: 3),
                          Text(
                            todo.note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13, color: AppColors.textMuted),
                          ),
                        ],
                        if (label != null ||
                            todo.recurrence != Recurrence.none) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              if (label != null) ...[
                                Icon(Icons.schedule_rounded,
                                    size: 13, color: metaColor),
                                const SizedBox(width: 4),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: metaColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              if (todo.recurrence != Recurrence.none) ...[
                                const Icon(Icons.repeat_rounded,
                                    size: 13, color: AppColors.textMuted),
                                const SizedBox(width: 4),
                                Text(
                                  _recurrenceLabel(todo.recurrence),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              _DoneButton(
                check: check,
                completed: todo.isCompleted,
                onTap: toggle,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty ring that fills and draws its tick as a task is completed.
class _DoneButton extends StatelessWidget {
  final double check;
  final bool completed;
  final VoidCallback onTap;

  const _DoneButton({
    required this.check,
    required this.completed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final done = check > 0;
    return Semantics(
      button: true,
      label: completed ? 'Mark not done' : 'Mark done',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          // A generous target around the circle.
          padding: const EdgeInsets.all(16),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? AppColors.dark : Colors.transparent,
              border: Border.all(
                color: done
                    ? AppColors.dark
                    : AppColors.textMuted.withValues(alpha: 0.45),
                width: 2,
              ),
            ),
            child: CustomPaint(
              painter: CheckPainter(check, color: AppColors.primary),
            ),
          ),
        ),
      ),
    );
  }
}

// ── View-mode toggle ────────────────────────────────────────────────────────

/// Segmented List / Calendar switch shown in the dark header.
class _ViewModeToggle extends StatelessWidget {
  final TodoController ctrl;

  const _ViewModeToggle({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final mode = ctrl.viewMode.value;
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            _segment(
              icon: Icons.format_list_bulleted_rounded,
              selected: mode == 'list',
              onTap: () => ctrl.viewMode.value = 'list',
            ),
            _segment(
              icon: Icons.calendar_month_rounded,
              selected: mode == 'calendar',
              onTap: () => ctrl.viewMode.value = 'calendar',
            ),
          ],
        ),
      );
    });
  }

  Widget _segment({
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Icon(
          icon,
          size: 18,
          color: selected ? AppColors.dark : AppColors.textMuted,
        ),
      ),
    );
  }
}

// ── Calendar view ───────────────────────────────────────────────────────────

const _kWeekdayLabels = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
const _kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

/// Month grid with per-day task markers, plus the selected day's task list.
class _CalendarView extends StatelessWidget {
  final TodoController ctrl;
  final void Function(TodoModel) onEdit;

  const _CalendarView({required this.ctrl, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final month = ctrl.focusedMonth.value;
      final selected = ctrl.selectedDay.value;
      final dayTasks = ctrl.todosForDay(selected);

      return ListView(
        padding: EdgeInsets.fromLTRB(
            20, 20, 20, 100 + AppNavBar.overlap(context)),
        children: [
          _buildMonthCard(month, selected),
          const SizedBox(height: 20),
          _buildSelectedHeader(selected, dayTasks.length),
          const SizedBox(height: 12),
          if (dayTasks.isEmpty)
            _buildEmptyDay()
          else
            ...dayTasks.map(
              (t) => _TodoTile(
                key: ValueKey(t.id),
                todo: t,
                onToggle: () => ctrl.toggleComplete(t.id),
                onDelete: () => ctrl.deleteTodo(t.id),
                onEdit: () => onEdit(t),
              ),
            ),
        ],
      );
    });
  }

  Widget _buildMonthCard(DateTime month, DateTime selected) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Month header with navigation arrows
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_kMonthNames[month.month - 1]} ${month.year}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Row(
                  children: [
                    _navButton(
                      Icons.chevron_left_rounded,
                      ctrl.goToPreviousMonth,
                    ),
                    const SizedBox(width: 4),
                    _navButton(
                      Icons.chevron_right_rounded,
                      ctrl.goToNextMonth,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Weekday labels
          Row(
            children: _kWeekdayLabels
                .map((d) => Expanded(
                      child: Center(
                        child: Text(
                          d,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 6),
          _buildDayGrid(month, selected),
        ],
      ),
    );
  }

  Widget _navButton(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: AppColors.textPrimary),
      ),
    );
  }

  Widget _buildDayGrid(DateTime month, DateTime selected) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Sunday-first grid: DateTime.weekday is Mon=1..Sun=7 → Sun maps to 0.
    final leadingBlanks = firstOfMonth.weekday % 7;
    final totalCells = leadingBlanks + daysInMonth;
    final rows = (totalCells / 7).ceil();

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Column(
      children: List.generate(rows, (row) {
        return Row(
          children: List.generate(7, (col) {
            final cellIndex = row * 7 + col;
            final dayNum = cellIndex - leadingBlanks + 1;
            if (dayNum < 1 || dayNum > daysInMonth) {
              return const Expanded(child: SizedBox(height: 44));
            }
            final date = DateTime(month.year, month.month, dayNum);
            final isSelected = date == selected;
            final isToday = date == today;
            final hasTasks = ctrl.hasTasksOn(date);

            return Expanded(
              child: GestureDetector(
                onTap: () => ctrl.selectDay(date),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.dark
                            : isToday
                                ? AppColors.primary.withValues(alpha: 0.15)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight:
                                  isToday || isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w400,
                              color: isSelected
                                  ? AppColors.surface
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            width: 4,
                            height: 4,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hasTasks
                                  ? AppColors.primary
                                  : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        );
      }),
    );
  }

  Widget _buildSelectedHeader(DateTime selected, int count) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = selected.difference(today).inDays;
    String label;
    if (diff == 0) {
      label = 'Today';
    } else if (diff == 1) {
      label = 'Tomorrow';
    } else if (diff == -1) {
      label = 'Yesterday';
    } else {
      label = '${_kMonthNames[selected.month - 1]} ${selected.day}';
    }

    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          count == 1 ? '1 task' : '$count tasks',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyDay() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: const Text(
        'No tasks on this day',
        style: TextStyle(
          fontSize: 14,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

// ── Recurrence picker ──────────────────────────────────────────────────────

class _RecurrencePicker extends StatelessWidget {
  final Recurrence value;
  final ValueChanged<Recurrence> onChanged;

  const _RecurrencePicker({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Repeat',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: _kRecurrenceOptions.map((opt) {
            final (recurrence, label) = opt;
            final selected = value == recurrence;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => onChanged(recurrence),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected ? AppColors.primary : AppColors.border,
                    ),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? AppColors.dark
                          : AppColors.textMuted,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

// ── Add sheet ──────────────────────────────────────────────────────────────

class _AddTodoSheet extends StatefulWidget {
  final TodoController controller;
  final TodoModel? initialTodo;

  const _AddTodoSheet({required this.controller, this.initialTodo});

  @override
  State<_AddTodoSheet> createState() => _AddTodoSheetState();
}

class _AddTodoSheetState extends State<_AddTodoSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _noteCtrl;
  DateTime? _dueDate;
  TimeOfDay? _dueTime;
  Recurrence _recurrence = Recurrence.none;
  bool _saving = false;
  bool _saved = false;

  bool get _isEditing => widget.initialTodo != null;

  @override
  void initState() {
    super.initState();
    final t = widget.initialTodo;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _noteCtrl = TextEditingController(text: t?.note ?? '');
    if (t?.dueDate != null) {
      _dueDate = DateTime(
          t!.dueDate!.year, t.dueDate!.month, t.dueDate!.day);
      if (t.dueDate!.hour != 0 || t.dueDate!.minute != 0) {
        _dueTime = TimeOfDay(
            hour: t.dueDate!.hour, minute: t.dueDate!.minute);
      }
      _recurrence = t.recurrence;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.dark,
            onPrimary: AppColors.surface,
            surface: AppColors.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime ?? TimeOfDay.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.dark,
            onPrimary: AppColors.surface,
            surface: AppColors.surface,
            secondary: AppColors.dark,
            onSecondary: AppColors.surface,
            // AM/PM toggle selected state
            tertiaryContainer: AppColors.dark,
            onTertiaryContainer: AppColors.surface,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueTime = picked);
  }

  Future<void> _save() async {
    if (_titleCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    DateTime? combined;
    if (_dueDate != null) {
      final t = _dueTime;
      combined = t != null
          ? DateTime(
              _dueDate!.year, _dueDate!.month, _dueDate!.day, t.hour, t.minute)
          : DateTime(_dueDate!.year, _dueDate!.month, _dueDate!.day);
    }
    var ok = true;
    if (_isEditing) {
      await widget.controller.updateTodo(
        id: widget.initialTodo!.id,
        title: _titleCtrl.text,
        note: _noteCtrl.text,
        dueDate: combined,
        recurrence: combined != null ? _recurrence : Recurrence.none,
      );
    } else {
      ok = await widget.controller.addTodo(
        title: _titleCtrl.text,
        note: _noteCtrl.text,
        dueDate: combined,
        recurrence: combined != null ? _recurrence : Recurrence.none,
      );
    }
    if (!ok) {
      if (mounted) Navigator.pop(context);
      return;
    }
    if (!mounted) return;
    setState(() => _saved = true);
    await successBeat(context);
    // The user may have dismissed the sheet in the meantime.
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  String _formatTime(TimeOfDay t) {
    final h = t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod;
    final m = t.minute.toString().padLeft(2, '0');
    final period = t.period == DayPeriod.am ? 'AM' : 'PM';
    return '$h:$m $period';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: context.sheetBottomInset),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 20),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            Text(
              _isEditing ? 'Edit Task' : 'New Task',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),

            const SizedBox(height: 16),

            // Title field
            AppTextField(
              label: 'Task title',
              controller: _titleCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
            ),

            const SizedBox(height: 12),

            // Note field
            AppTextField(
              label: 'Note (optional)',
              controller: _noteCtrl,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
            ),

            const SizedBox(height: 12),

            // Due date + time row
            Row(
              children: [
                // Date button
                GestureDetector(
                  onTap: _pickDate,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: _dueDate != null
                          ? AppColors.dark
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _dueDate != null
                            ? AppColors.dark
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_today_rounded,
                          size: 15,
                          color: _dueDate != null
                              ? AppColors.surface
                              : AppColors.textMuted,
                        ),
                        const SizedBox(width: 7),
                        Text(
                          _dueDate != null
                              ? _formatDate(_dueDate!)
                              : 'Date',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _dueDate != null
                                ? AppColors.surface
                                : AppColors.textMuted,
                          ),
                        ),
                        if (_dueDate != null) ...[
                          const SizedBox(width: 7),
                          GestureDetector(
                            onTap: () => setState(() {
                              _dueDate = null;
                              _dueTime = null;
                              _recurrence = Recurrence.none;
                            }),
                            child: Icon(
                              Icons.close_rounded,
                              size: 13,
                              color: AppColors.surface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // Time button — only visible once a date is chosen
                if (_dueDate != null) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _pickTime,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: _dueTime != null
                            ? AppColors.primary
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _dueTime != null
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.access_time_rounded,
                            size: 15,
                            color: _dueTime != null
                                ? AppColors.dark
                                : AppColors.textMuted,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            _dueTime != null
                                ? _formatTime(_dueTime!)
                                : 'Time',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _dueTime != null
                                  ? AppColors.dark
                                  : AppColors.textMuted,
                            ),
                          ),
                          if (_dueTime != null) ...[
                            const SizedBox(width: 7),
                            GestureDetector(
                              onTap: () =>
                                  setState(() => _dueTime = null),
                              child: const Icon(
                                Icons.close_rounded,
                                size: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),

            // Recurrence picker — only when a date is chosen
            if (_dueDate != null) ...[
              const SizedBox(height: 12),
              _RecurrencePicker(
                value: _recurrence,
                onChanged: (r) => setState(() => _recurrence = r),
              ),
            ],

            const SizedBox(height: 20),

            // Save button
            AppButton(
              label: _isEditing ? 'Save Changes' : 'Add Task',
              backgroundColor: AppColors.dark,
              isLoading: _saving,
              isSuccess: _saved,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}
