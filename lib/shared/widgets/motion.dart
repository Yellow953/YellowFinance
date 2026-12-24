/// The app's shared animations. Every one of them collapses to an instant
/// change when the phone asks for reduced motion.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';

/// [duration], or zero when the user has turned animations off.
Duration motion(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

/// Holds a save button's success tick long enough to be seen. Call before
/// closing the form; the data is expected to be stored already.
Future<void> successBeat(BuildContext context) {
  HapticFeedback.mediumImpact();
  return Future<void>.delayed(
      motion(context, const Duration(milliseconds: 650)));
}

// ── Press feedback ────────────────────────────────────────────────────────

/// Tappable that shrinks slightly while held.
class Pressable extends StatefulWidget {
  final VoidCallback? onTap;
  final Widget child;

  const Pressable({super.key, required this.onTap, required this.child});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (mounted && _down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: enabled ? () => _set(false) : null,
      child: AnimatedScale(
        scale: _down ? 0.97 : 1,
        duration: motion(context, const Duration(milliseconds: 100)),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

// ── Rolling amount ────────────────────────────────────────────────────────

/// A money figure that counts towards its new value instead of snapping.
///
/// The last value shown under [memoryKey] is remembered, so coming back to a
/// screen only rolls if the figure actually changed. Without a key (or the
/// first time) it counts up from zero.
class RollingAmount extends StatefulWidget {
  final int cents;
  final String? memoryKey;
  final Widget Function(BuildContext context, int cents) builder;

  const RollingAmount({
    super.key,
    required this.cents,
    required this.builder,
    this.memoryKey,
  });

  static final Map<String, int> _lastShown = {};

  @override
  State<RollingAmount> createState() => _RollingAmountState();
}

class _RollingAmountState extends State<RollingAmount> {
  late final double _from;

  @override
  void initState() {
    super.initState();
    // Read now, before build() overwrites it with the new figure.
    _from = (RollingAmount._lastShown[widget.memoryKey] ?? 0).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final key = widget.memoryKey;
    if (key != null) RollingAmount._lastShown[key] = widget.cents;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: _from, end: widget.cents.toDouble()),
      duration: motion(context, const Duration(milliseconds: 700)),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) => widget.builder(context, value.round()),
    );
  }
}

// ── Chart entrance ────────────────────────────────────────────────────────

/// Runs [builder] from 0 to 1 once, when first shown. Stays alive inside lazy
/// lists so scrolling away and back doesn't replay it.
class GrowIn extends StatefulWidget {
  final Widget Function(BuildContext context, double t) builder;

  const GrowIn({super.key, required this.builder});

  @override
  State<GrowIn> createState() => _GrowInState();
}

class _GrowInState extends State<GrowIn> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, const Duration(milliseconds: 800)),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => widget.builder(context, t),
    );
  }
}

// ── Progress bar ──────────────────────────────────────────────────────────

/// Progress bar that fills from empty and blends between colours.
class AnimatedBar extends StatelessWidget {
  final double ratio;
  final Color color;
  final Color background;
  final double height;

  const AnimatedBar({
    super.key,
    required this.ratio,
    required this.color,
    required this.background,
    this.height = 8,
  });

  @override
  Widget build(BuildContext context) {
    final duration = motion(context, const Duration(milliseconds: 700));
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: height,
        color: background,
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
          duration: duration,
          curve: Curves.easeOutCubic,
          builder: (_, value, _) => FractionallySizedBox(
            widthFactor: value,
            heightFactor: 1,
            child: AnimatedContainer(duration: duration, color: color),
          ),
        ),
      ),
    );
  }
}

// ── Confetti ──────────────────────────────────────────────────────────────

/// Fires a short confetti burst from the centre of [context]'s widget.
void burstConfetti(BuildContext context) {
  if (MediaQuery.disableAnimationsOf(context)) return;
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return;
  final overlay = Overlay.of(context, rootOverlay: true);
  final overlayBox = overlay.context.findRenderObject() as RenderBox;
  final origin = box.localToGlobal(
    box.size.center(Offset.zero),
    ancestor: overlayBox,
  );

  HapticFeedback.mediumImpact();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => Positioned.fill(
      child: IgnorePointer(
        child: _Confetti(
          origin: origin,
          onDone: () {
            entry.remove();
            entry.dispose();
          },
        ),
      ),
    ),
  );
  overlay.insert(entry);
}

class _Confetti extends StatefulWidget {
  final Offset origin;
  final VoidCallback onDone;

  const _Confetti({required this.origin, required this.onDone});

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward().whenComplete(widget.onDone);

  final List<({double angle, double speed, double spin, Color color})>
      _pieces = () {
    final random = math.Random();
    const colors = [
      AppColors.primary,
      AppColors.success,
      AppColors.dark,
      AppColors.danger,
    ];
    return List.generate(
      36,
      (i) => (
        angle: random.nextDouble() * 2 * math.pi,
        speed: 60 + random.nextDouble() * 110,
        spin: random.nextDouble() * 10 - 5,
        color: colors[i % colors.length],
      ),
    );
  }();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _ConfettiPainter(_ctrl, widget.origin, _pieces),
      );
}

class _ConfettiPainter extends CustomPainter {
  final Animation<double> t;
  final Offset origin;
  final List<({double angle, double speed, double spin, Color color})> pieces;

  _ConfettiPainter(this.t, this.origin, this.pieces) : super(repaint: t);

  @override
  void paint(Canvas canvas, Size size) {
    final v = t.value;
    final spread = Curves.easeOutCubic.transform(v);
    final paint = Paint();
    for (final p in pieces) {
      final position = origin +
          Offset(math.cos(p.angle), math.sin(p.angle)) * (p.speed * spread) +
          Offset(0, 130 * v * v); // gravity
      paint.color = p.color;
      canvas
        ..save()
        ..translate(position.dx, position.dy)
        ..rotate(p.spin * v)
        ..scale(1 - v * v * v) // shrink away
        ..drawRect(const Rect.fromLTWH(-3.5, -2, 7, 4), paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}

/// Bursts confetti when [value] changes in a way [when] considers worth it.
/// Nothing fires on first build, so already-reached milestones stay quiet.
class CelebrateOn<T> extends StatefulWidget {
  final T value;
  final bool Function(T before, T after) when;
  final Widget child;

  const CelebrateOn({
    super.key,
    required this.value,
    required this.when,
    required this.child,
  });

  @override
  State<CelebrateOn<T>> createState() => _CelebrateOnState<T>();
}

class _CelebrateOnState<T> extends State<CelebrateOn<T>> {
  @override
  void didUpdateWidget(CelebrateOn<T> old) {
    super.didUpdateWidget(old);
    if (widget.when(old.value, widget.value)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) burstConfetti(context);
      });
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ── Task completion ───────────────────────────────────────────────────────

/// Plays the "done" sequence before committing a toggle: the check draws, the
/// title strikes through and, if [leaves] the list, the row glides down and
/// closes up.
///
/// [onToggle] is called exactly once per tap, including when the row is
/// disposed mid-animation (tab switch, fast scroll) — a tap is never lost.
class CompletionAnimator extends StatefulWidget {
  final bool completed;
  final bool leaves;
  final VoidCallback onToggle;

  /// `check` and `strike` run 0 → 1 while a task is being completed.
  final Widget Function(
    BuildContext context,
    double check,
    double strike,
    VoidCallback toggle,
  ) builder;

  const CompletionAnimator({
    super.key,
    required this.completed,
    required this.leaves,
    required this.onToggle,
    required this.builder,
  });

  @override
  State<CompletionAnimator> createState() => _CompletionAnimatorState();
}

class _CompletionAnimatorState extends State<CompletionAnimator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(vsync: this);
  bool _pending = false;

  Future<void> _toggle() async {
    if (_pending) return;
    HapticFeedback.lightImpact();
    final duration = motion(context, const Duration(milliseconds: 850));
    if (duration == Duration.zero) {
      widget.onToggle();
      return;
    }
    _pending = true;
    _ctrl.duration = duration;
    // Un-completing has no flourish, and a task that stays put has no exit.
    final from = widget.completed ? 0.65 : 0.0;
    final to = widget.leaves ? 1.0 : 0.65;
    try {
      _ctrl.value = from;
      await _ctrl.animateTo(to, duration: duration * (to - from));
    } on TickerCanceled {
      return; // dispose() commits.
    }
    if (!mounted || !_pending) return;
    _pending = false;
    widget.onToggle();
    _ctrl.value = 0;
  }

  @override
  void dispose() {
    if (_pending) {
      _pending = false;
      // Deferred: state can't be written while the tree is being torn down.
      scheduleMicrotask(widget.onToggle);
    }
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final v = _ctrl.value;
        final active = _ctrl.isAnimating && !widget.completed;
        final check = active
            ? const Interval(0, 0.35, curve: Curves.easeOut).transform(v)
            : (widget.completed ? 1.0 : 0.0);
        final strike = active
            ? const Interval(0.15, 0.55, curve: Curves.easeInOut).transform(v)
            : 0.0;
        final exit = widget.leaves
            ? const Interval(0.65, 1, curve: Curves.easeInCubic).transform(v)
            : 0.0;

        return ClipRect(
          child: Align(
            alignment: Alignment.topCenter,
            heightFactor: 1 - exit,
            child: Transform.translate(
              offset: Offset(0, 24 * exit),
              child: widget.builder(context, check, strike, _toggle),
            ),
          ),
        );
      },
    );
  }
}

/// Draws the first [progress] of a tick mark.
class CheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  const CheckPainter(this.progress, {this.color = AppColors.surface});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * 0.24, size.height * 0.52)
      ..lineTo(size.width * 0.43, size.height * 0.70)
      ..lineTo(size.width * 0.77, size.height * 0.32);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(CheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// Draws a strike-through across the first [progress] of its child.
class StrikePainter extends CustomPainter {
  final double progress;

  const StrikePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final y = size.height / 2;
    canvas.drawLine(
      Offset(0, y),
      Offset(size.width * progress, y),
      Paint()
        ..color = AppColors.textMuted
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(StrikePainter old) => old.progress != progress;
}

// ── Swipe to delete ───────────────────────────────────────────────────────

/// Row that swipes all the way off to the left, stretching a delete button out
/// behind it, then asks for confirmation. Cancelling brings the row back.
/// Letting go before half way slides it back without asking.
class SwipeToDelete extends StatefulWidget {
  final Key itemKey;
  final Future<bool?> Function() confirm;
  final VoidCallback onDelete;

  /// The child's own margin, so the button lines up with the card itself.
  final EdgeInsets margin;
  final Widget child;

  const SwipeToDelete({
    required this.itemKey,
    required this.confirm,
    required this.onDelete,
    required this.child,
    this.margin = EdgeInsets.zero,
  }) : super(key: itemKey);

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete>
    with TickerProviderStateMixin {
  /// Fraction of the row that must be dragged before letting go deletes.
  static const _threshold = 0.5;

  /// Flick speed, in pixels per second, that commits from any distance.
  static const _flick = 700.0;

  /// Space between the departing row and the button, closed up by the end.
  static const _gap = 8.0;

  /// 0 closed, 1 fully off screen.
  late final _slide = AnimationController(vsync: this);

  /// 1 full height, 0 collapsed after deleting.
  late final _size = AnimationController(vsync: this, value: 1);

  /// True while the confirmation is up, when further dragging is ignored.
  bool _asking = false;

  @override
  void dispose() {
    _slide.dispose();
    _size.dispose();
    super.dispose();
  }

  Future<void> _slideTo(double target) => _slide.animateTo(
        target,
        duration: motion(context, const Duration(milliseconds: 250)),
        curve: Curves.easeOutCubic,
      );

  void _dragUpdate(DragUpdateDetails details) {
    if (_asking) return;
    final before = _slide.value;
    _slide.value -= details.primaryDelta! / context.size!.width;
    // A tap under the finger once letting go would delete.
    if (before < _threshold && _slide.value >= _threshold) {
      HapticFeedback.mediumImpact();
    }
  }

  void _dragEnd(double velocity) {
    if (_asking) return;
    final commit = velocity < -_flick ||
        (velocity <= _flick && _slide.value >= _threshold);
    if (commit) {
      _ask();
    } else {
      _slideTo(0);
    }
  }

  Future<void> _ask() async {
    _asking = true;
    await _slideTo(1);
    if (!mounted) return;
    // Held now: a confirmed delete must happen even if the row goes away.
    final delete = widget.onDelete;
    final confirmed = await widget.confirm() ?? false;
    if (!confirmed) {
      if (!mounted) return;
      _asking = false;
      _slideTo(0);
      return;
    }
    if (mounted) {
      // Let the popup finish leaving, so its text isn't seen over the rows
      // moving up underneath.
      await Future<void>.delayed(
          motion(context, const Duration(milliseconds: 300)));
    }
    if (mounted) {
      await _size.animateTo(
        0,
        duration: motion(context, const Duration(milliseconds: 250)),
        curve: Curves.easeInCubic,
      );
    }
    delete();
    // If the row survived (the delete was refused), bring it back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _asking = false;
      _slide.value = 0;
      _size.value = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onHorizontalDragUpdate: _dragUpdate,
        onHorizontalDragEnd: (d) => _dragEnd(d.primaryVelocity ?? 0),
        onHorizontalDragCancel: () => _dragEnd(0),
        child: LayoutBuilder(
          builder: (context, constraints) => AnimatedBuilder(
            animation: _slide,
            child: widget.child,
            builder: (context, child) {
              final revealed = constraints.maxWidth * _slide.value;
              // Nothing left to separate once the row is gone, so the button
              // ends up exactly as wide as the card was.
              final gap = _gap * (1 - _slide.value);
              return Stack(
                children: [
                  if (revealed > gap)
                    Positioned(
                      top: widget.margin.top,
                      bottom: widget.margin.bottom,
                      right: 0,
                      width: revealed - gap,
                      child: const _DeleteButton(),
                    ),
                  Transform.translate(
                    offset: Offset(-revealed, 0),
                    child: child,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: AppColors.danger,
        borderRadius: BorderRadius.circular(12),
      ),
      // The bin keeps its size while the button is still narrower than it.
      child: const OverflowBox(
        maxWidth: double.infinity,
        child: Icon(
          Icons.delete_outline_rounded,
          size: 22,
          color: AppColors.surface,
        ),
      ),
    );
  }
}
