import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/services/user_prefs.dart';
import '../../../shared/widgets/motion.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_text_styles.dart';
import '../../../data/models/todo_model.dart';
import '../../../core/utils/formatters.dart';
import '../../../routes/app_routes.dart';
import '../../../shared/widgets/link_row.dart';
import '../../../shared/widgets/nav_bar.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/transaction_tile.dart';
import '../../auth/controllers/auth_controller.dart';
import '../../budgets/controllers/budget_controller.dart';
import '../controllers/home_controller.dart';

/// Home screen.
class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final _controller = Get.find<HomeController>();
  final _authCtrl = Get.find<AuthController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dark, not the page background: the pinned bar's rounded bottom corners
      // are cut out of it, and at rest there is no content behind them. Against
      // a light scaffold those cut-outs would read as two pale notches under
      // the header; against dark they disappear into the hero below.
      backgroundColor: AppColors.dark,
      extendBody: true,
      bottomNavigationBar: AppNavBar(
        currentIndex: 0,
        onTap: (i) {
          if (i != 0) Get.offNamed(AppNavBar.routes[i]);
        },
      ),
      body: CustomScrollView(
          physics: const ClampingScrollPhysics(),
          slivers: [
            // ── Pinned status-bar strip ──────────────────────────────────
            SliverAppBar(
              pinned: true,
              automaticallyImplyLeading: false,
              backgroundColor: AppColors.dark,
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 0,
              // Rounds the header itself rather than relying on the light
              // sheet's rounded top, which scrolls away — so the corners
              // survive into the pinned state instead of squaring off.
              shape: const RoundedRectangleBorder(
                borderRadius:
                    BorderRadius.vertical(bottom: Radius.circular(28)),
              ),
            ),

            // ── Balance + stats (scrolls away) ──────────────────────────
            SliverToBoxAdapter(
              child: Container(
                color: AppColors.dark,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'This Month',
                          style: TextStyle(
                              fontSize: 13, color: AppColors.textMuted),
                        ),
                        const Spacer(),
                        Obx(() => _PrivacyToggle(
                              hidden: _authCtrl.hideBalances.value,
                              onTap: _authCtrl.toggleHideBalances,
                            )),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Obx(() {
                      // Skeletons rather than zeroes: "$0.00" is a real figure
                      // and reads as fact until it suddenly isn't.
                      if (_controller.isLoading.value) {
                        return const _HeroSkeleton();
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _HeroAmount(
                                  label: 'Income',
                                  amount: _controller.totalIncomeCents.value,
                                  color: AppColors.success,
                                  hidden: _authCtrl.hideBalances.value,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _HeroAmount(
                                  label: 'Expenses',
                                  amount: _controller.totalExpenseCents.value,
                                  color: AppColors.danger,
                                  hidden: _authCtrl.hideBalances.value,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _StatPill(
                                  label: 'Balance',
                                  amount: _controller.totalBalanceCents.value,
                                  color: AppColors.primary,
                                  icon: Icons.account_balance_wallet_outlined,
                                  hidden: _authCtrl.hideBalances.value,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _StatPill(
                                  label: 'Spent today',
                                  amount: _controller.todaySpentCents.value,
                                  color: AppColors.danger,
                                  icon: Icons.today_rounded,
                                  hidden: _authCtrl.hideBalances.value,
                                ),
                              ),
                            ],
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),

            // ── Quick entry ──────────────────────────────────────────────
            SliverToBoxAdapter(
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _AddButtons(),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _AddButton(
                            label: 'Add Task',
                            icon: Icons.task_alt_rounded,
                            iconColor: AppColors.primary,
                            dark: false,
                            onTap: () => Get.toNamed(
                              AppRoutes.TODOS,
                              arguments: 'add',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _AddButton(
                            label: 'Add Sport',
                            icon: Icons.fitness_center_rounded,
                            iconColor: AppColors.primary,
                            dark: false,
                            onTap: () => Get.toNamed(
                              AppRoutes.SPORTS,
                              arguments: 'add',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const _BudgetAlert(),
                    const SizedBox(height: 20),
                    Obx(
                      () =>
                          _TasksSection(todos: _controller.openTodos.toList()),
                    ),
                    const SizedBox(height: 20),
                    _SectionHeader(
                      title: 'Recent',
                      onSeeAll: () => Get.toNamed(AppRoutes.TRANSACTIONS),
                    ),
                  ],
                ),
              ),
            ),

            // ── Transactions, grouped by day ─────────────────────────────
            SliverToBoxAdapter(
              child: Obx(() {
                if (_controller.isLoading.value) {
                  // Skeleton rows rather than a spinner, so the list settles
                  // into place instead of the page jumping when data lands.
                  return const _TransactionListSkeleton();
                }
                final groups = _controller.recentByDay;
                if (groups.isEmpty) {
                  return const ColoredBox(
                    color: AppColors.background,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: _EmptyCard(
                        child: _EmptyState(
                          icon: Icons.receipt_long_rounded,
                          tint: AppColors.dark,
                          title: 'No transactions yet',
                          subtitle: 'Tap Add Expense to record your first one',
                        ),
                      ),
                    ),
                  );
                }
                final hide = _authCtrl.hideBalances.value;
                return ColoredBox(
                  color: AppColors.background,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final g in groups) ...[
                          _DayHeader(
                            day: g.day,
                            spentCents: g.spentCents,
                            hidden: hide,
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              children: [
                                for (var i = 0; i < g.txns.length; i++) ...[
                                  TransactionTile(
                                    transaction: g.txns[i],
                                    hideAmount: hide,
                                    onTap: () => Get.toNamed(
                                      AppRoutes.ADD_TRANSACTION,
                                      arguments: g.txns[i],
                                    ),
                                  ),
                                  if (i < g.txns.length - 1)
                                    const Divider(
                                      height: 1,
                                      indent: 72,
                                      endIndent: 16,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
            ),

            // ── Less-frequent destinations ───────────────────────────────
            // Budgets and the diary have no tab of their own, so this is
            // their way in; Sports sits with them as it's rarely used now.
            // Kept at the bottom because these are visited a few times a
            // month, not a few times a day.
            const SliverToBoxAdapter(
              child: ColoredBox(
                color: AppColors.background,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
                  child: _MoreLinks(),
                ),
              ),
            ),

            // ── Bottom padding ───────────────────────────────────────────
            SliverToBoxAdapter(
              child: ColoredBox(
                color: AppColors.background,
                child: SizedBox(height: 100 + AppNavBar.overlap(context)),
              ),
            ),

            // Paints the page colour over any viewport left unfilled by short
            // content — the scaffold beneath is dark for the header's corners,
            // and would otherwise show through below the list.
            const SliverFillRemaining(
              hasScrollBody: false,
              child: ColoredBox(color: AppColors.background),
            ),
          ],
        ),
    );
  }
}

// ── Loading placeholders ───────────────────────────────────────────────────

/// Stand-in for the dark header figures, matching their footprint so the
/// header doesn't resize when the real numbers arrive.
class _HeroSkeleton extends StatelessWidget {
  const _HeroSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 56, height: 12, onDark: true),
                  SizedBox(height: 10),
                  SkeletonBox(width: 120, height: 26, onDark: true),
                ],
              ),
            ),
            SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 66, height: 12, onDark: true),
                  SizedBox(height: 10),
                  SkeletonBox(width: 120, height: 26, onDark: true),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: SkeletonBox(height: 44, radius: 12, onDark: true)),
            SizedBox(width: 8),
            Expanded(child: SkeletonBox(height: 44, radius: 12, onDark: true)),
          ],
        ),
      ],
    );
  }
}

/// Stand-in for the recent transactions list.
class _TransactionListSkeleton extends StatelessWidget {
  const _TransactionListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < 3; i++) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      SkeletonBox(width: 40, height: 40, radius: 12),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(width: 110, height: 13),
                            SizedBox(height: 8),
                            SkeletonBox(width: 70, height: 11),
                          ],
                        ),
                      ),
                      SizedBox(width: 16),
                      SkeletonBox(width: 68, height: 14),
                    ],
                  ),
                ),
                if (i < 2)
                  const Divider(height: 1, indent: 72, endIndent: 16),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Stat pill ──────────────────────────────────────────────────────────────

/// Large hero figure in the dark header (income / expenses).
class _HeroAmount extends StatelessWidget {
  final String label;
  final int amount;
  final Color color;
  final bool hidden;

  const _HeroAmount({
    required this.label,
    required this.amount,
    required this.color,
    this.hidden = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: RollingAmount(
            cents: amount,
            memoryKey: UserPrefs.keyFor('home_$label'),
            builder: (_, value) => Text(
              hidden ? '••••••' : Formatters.currency(value),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.surface,
                letterSpacing: -1,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pill toggle for privacy mode. Names the action it will take ("Hide" /
/// "Show") and turns yellow while amounts are masked, so the active state
/// is obvious at a glance.
class _PrivacyToggle extends StatelessWidget {
  const _PrivacyToggle({required this.hidden, required this.onTap});

  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = hidden ? AppColors.primary : AppColors.textMuted;
    return Semantics(
      button: true,
      label: hidden ? 'Show amounts' : 'Hide amounts',
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: hidden
                ? AppColors.primary.withValues(alpha: 0.14)
                : Colors.white.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: hidden
                  ? AppColors.primary.withValues(alpha: 0.35)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                layoutBuilder: (current, _) => current!,
                transitionBuilder: (child, anim) =>
                    ScaleTransition(scale: anim, child: child),
                child: Icon(
                  hidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  key: ValueKey(hidden),
                  size: 16,
                  color: fg,
                ),
              ),
              const SizedBox(width: 6),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
                child: Text(hidden ? 'Show' : 'Hide'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int amount;
  final Color color;
  final IconData icon;
  final bool hidden;

  const _StatPill({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    this.hidden = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
            ),
            child: Icon(icon, color: color, size: 13),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 10, color: AppColors.textMuted)),
                RollingAmount(
                  cents: amount,
                  memoryKey: UserPrefs.keyFor('home_$label'),
                  builder: (_, value) => Text(
                    hidden ? '••••' : Formatters.currency(value),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.surface,
                    ),
                    overflow: TextOverflow.ellipsis,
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

// ── Add buttons ───────────────────────────────────────────────────────────

/// The two entry points, equal in size. Expense — logged several times a day —
/// is the dark one, so the eye lands on it first.
class _AddButtons extends StatelessWidget {
  const _AddButtons();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _AddButton(
            label: 'Add Expense',
            icon: Icons.remove_rounded,
            iconColor: AppColors.danger,
            dark: true,
            onTap: () => Get.toNamed(
              AppRoutes.ADD_TRANSACTION,
              arguments: AppConstants.txnExpense,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _AddButton(
            label: 'Add Income',
            icon: Icons.add_rounded,
            iconColor: AppColors.success,
            dark: false,
            onTap: () => Get.toNamed(
              AppRoutes.ADD_TRANSACTION,
              arguments: AppConstants.txnIncome,
            ),
          ),
        ),
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconColor;
  final bool dark;
  final VoidCallback onTap;

  const _AddButton({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.dark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 72,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: dark ? AppColors.dark : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: dark ? AppColors.dark : AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: dark ? 0.2 : 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: dark ? AppColors.surface : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Budget alert ──────────────────────────────────────────────────────────

/// Shows the expense budget closest to (or past) its limit this month, with a
/// progress bar. Always visible when at least one budget exists; it turns
/// yellow from 80% and red once the limit is exceeded.
class _BudgetAlert extends StatelessWidget {
  const _BudgetAlert();

  static const _threshold = 0.8;

  @override
  Widget build(BuildContext context) {
    final budgetCtrl = Get.find<BudgetController>();
    final authCtrl = Get.find<AuthController>();

    return Obx(() {
      if (budgetCtrl.isLoading.value) return const SizedBox.shrink();

      final progress = budgetCtrl.progressFor(
        type: AppConstants.txnExpense,
        month: DateTime.now(),
      );
      BudgetProgress? worst;
      var worstRatio = -1.0;
      var counted = 0;
      for (final p in progress) {
        final limit = p.budget.limitCents;
        if (limit <= 0) continue;
        counted++;
        final ratio = p.actualCents / limit;
        if (ratio > worstRatio) {
          worstRatio = ratio;
          worst = p;
        }
      }
      if (worst == null) return const SizedBox.shrink();

      final over = worst.actualCents > worst.budget.limitCents;
      final warn = !over && worstRatio >= _threshold;
      final hide = authCtrl.hideBalances.value;
      final remaining = worst.budget.limitCents - worst.actualCents;
      final detail = hide
          ? '${(worstRatio * 100).round()}%'
          : over
          ? '${Formatters.currency(-remaining)} over'
          : '${(worstRatio * 100).round()}% · '
                '${Formatters.currency(remaining)} left';
      final more = counted > 1 ? '  +${counted - 1} more' : '';
      final accent = over
          ? AppColors.danger
          : warn
          ? AppColors.primary
          : AppColors.success;

      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Pressable(
          onTap: () => Get.toNamed(AppRoutes.BUDGETS),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: over
                  ? AppColors.danger.withValues(alpha: 0.08)
                  : warn
                  ? AppColors.primary.withValues(alpha: 0.1)
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: over
                    ? AppColors.danger.withValues(alpha: 0.3)
                    : warn
                    ? AppColors.primary.withValues(alpha: 0.4)
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      over
                          ? Icons.error_outline_rounded
                          : warn
                          ? Icons.warning_amber_rounded
                          : Icons.pie_chart_outline_rounded,
                      size: 18,
                      color: over ? AppColors.danger : AppColors.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${worst.budget.label} ',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            TextSpan(text: detail),
                            TextSpan(
                              text: more,
                              style: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                AnimatedBar(
                  ratio: worstRatio,
                  color: accent,
                  background: AppColors.border,
                  height: 6,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

// ── Tasks section ─────────────────────────────────────────────────────────

/// The next few open tasks, soonest due first, with shortcuts to add one or
/// open the full list.
///
/// Read-only on purpose: completing a task also reschedules its reminders and
/// rolls recurring tasks forward, which lives in the Todos screen. A tap opens
/// that screen instead of duplicating the logic here.
class _TasksSection extends StatelessWidget {
  final List<TodoModel> todos;

  const _TasksSection({required this.todos});

  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final visible = todos.take(_shown).toList();
    final more = todos.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Tasks', style: AppTextStyles.titleMedium),
            if (todos.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                '${todos.length} open',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
            const Spacer(),
            _HeaderPill(
              label: 'See all',
              onTap: () => Get.offNamed(AppRoutes.TODOS),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: visible.isEmpty
              ? const _EmptyState(
                  icon: Icons.task_alt_rounded,
                  tint: AppColors.success,
                  title: 'All clear',
                  subtitle: 'No open tasks right now',
                )
              : Column(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      _TaskRow(todo: visible[i]),
                      if (i < visible.length - 1)
                        const Divider(height: 1, indent: 72, endIndent: 16),
                    ],
                    if (more > 0) ...[
                      const Divider(height: 1),
                      GestureDetector(
                        onTap: () => Get.offNamed(AppRoutes.TODOS),
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Center(
                            child: Text(
                              '+$more more',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// One open task: title, optional note, and when it's due.
class _TaskRow extends StatelessWidget {
  final TodoModel todo;

  const _TaskRow({required this.todo});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String? due;
    var overdue = false;
    var dueToday = false;
    if (todo.dueDate != null) {
      final d = todo.dueDate!;
      final day = DateTime(d.year, d.month, d.day);
      overdue = day.isBefore(today);
      dueToday = day == today;
      due = overdue
          ? 'Overdue'
          : dueToday
          ? 'Today'
          : day == today.add(const Duration(days: 1))
          ? 'Tomorrow'
          : Formatters.dateDayMonth(d);
    }

    return Pressable(
      onTap: () => Get.offNamed(AppRoutes.TODOS),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: overdue
                    ? AppColors.danger.withValues(alpha: 0.1)
                    : AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.radio_button_unchecked_rounded,
                size: 20,
                color: overdue ? AppColors.danger : AppColors.dark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    todo.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (todo.note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      todo.note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (due != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: overdue
                      ? AppColors.danger.withValues(alpha: 0.1)
                      : dueToday
                      ? AppColors.primary.withValues(alpha: 0.15)
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  due,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: overdue ? AppColors.danger : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Day header ────────────────────────────────────────────────────────────

/// Label above one day's transactions, with that day's spending on the right.
class _DayHeader extends StatelessWidget {
  final DateTime day;
  final int spentCents;
  final bool hidden;

  const _DayHeader({
    required this.day,
    required this.spentCents,
    required this.hidden,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final label = day == today
        ? 'Today'
        : day == today.subtract(const Duration(days: 1))
        ? 'Yesterday'
        : Formatters.dateDayMonth(day);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
      child: Row(
        children: [
          Text(label.toUpperCase(), style: AppTextStyles.labelSmall),
          const Spacer(),
          if (spentCents > 0)
            Text(
              hidden ? '••••' : '-${Formatters.currency(spentCents)}',
              style: AppTextStyles.labelSmall,
            ),
        ],
      ),
    );
  }
}

// ── More links ────────────────────────────────────────────────────────────

/// Quiet entry points for Budgets & Goals, the Diary and Sports.
class _MoreLinks extends StatelessWidget {
  const _MoreLinks();

  @override
  Widget build(BuildContext context) {
    final budgetCtrl = Get.find<BudgetController>();
    final authCtrl = Get.find<AuthController>();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Obx(() {
            var subtitle = 'Monthly limits and savings goals';
            if (!budgetCtrl.isLoading.value) {
              final now = DateTime.now();
              final expenses = budgetCtrl.progressFor(
                type: AppConstants.txnExpense,
                month: now,
              );
              if (expenses.isNotEmpty) {
                // Not a sum of the rows: budgets may share a category.
                final target = expenses.fold<int>(
                  0,
                  (a, p) => a + p.budget.limitCents,
                );
                final left =
                    target - budgetCtrl.combinedActualCents(expenses, now);
                subtitle = authCtrl.hideBalances.value
                    ? '•••• left this month'
                    : left >= 0
                    ? '${Formatters.currency(left)} left this month'
                    : '${Formatters.currency(-left)} over this month';
              } else if (budgetCtrl.goals.isNotEmpty) {
                final n = budgetCtrl.goals.length;
                subtitle = n == 1 ? '1 savings goal' : '$n savings goals';
              } else {
                subtitle = 'Set a monthly limit or savings goal';
              }
            }
            return LinkRow(
              icon: Icons.pie_chart_outline_rounded,
              title: 'Budgets & Goals',
              subtitle: subtitle,
              onTap: () => Get.toNamed(AppRoutes.BUDGETS),
            );
          }),
          const Divider(height: 1, indent: 72, endIndent: 16),
          LinkRow(
            icon: Icons.menu_book_rounded,
            title: 'Diary',
            subtitle: 'Write or look back',
            onTap: () => Get.toNamed(AppRoutes.DIARY),
          ),
          const Divider(height: 1, indent: 72, endIndent: 16),
          LinkRow(
            icon: Icons.fitness_center_rounded,
            title: 'Sports',
            subtitle: 'Workouts and streaks',
            onTap: () => Get.toNamed(AppRoutes.SPORTS),
          ),
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: AppTextStyles.titleMedium),
        if (onSeeAll != null) _HeaderPill(label: 'See all', onTap: onSeeAll!),
      ],
    );
  }
}

/// Small outlined pill button for section headers.
class _HeaderPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _HeaderPill({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.only(left: 14, right: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              Icons.chevron_right_rounded,
              size: 16,
              color: AppColors.dark,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Empty state ───────────────────────────────────────────────────────────

/// Bordered surface card matching the Tasks section container, so empty
/// states read the same across home sections.
class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

/// Shared empty-state row: tinted icon tile + title and muted subtitle.
class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 20, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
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
