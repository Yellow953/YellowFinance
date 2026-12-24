import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import 'motion.dart';

/// Primary full-width button.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final bool isOutlined;

  /// Shrinks the primary button into a tick to confirm the action landed.
  final bool isSuccess;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Widget? leading;

  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.isLoading = false,
    this.isOutlined = false,
    this.isSuccess = false,
    this.backgroundColor,
    this.foregroundColor,
    this.leading,
  });

  @override
  Widget build(BuildContext context) {
    if (isOutlined) {
      return _OutlinedAppButton(
        label: label,
        isLoading: isLoading,
        onPressed: onPressed,
        leading: leading,
        foregroundColor: foregroundColor,
      );
    }
    return _PrimaryAppButton(
      label: label,
      isLoading: isLoading,
      isSuccess: isSuccess,
      onPressed: onPressed,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
    );
  }
}

// ── Primary button ────────────────────────────────────────────────────────

class _PrimaryAppButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final bool isSuccess;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;

  const _PrimaryAppButton({
    required this.label,
    required this.isLoading,
    required this.isSuccess,
    this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.dark;
    final fg = foregroundColor ?? AppColors.surface;
    final disabled = !isSuccess && (isLoading || onPressed == null);

    return SizedBox(
      height: 54,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) => Center(
          child: Pressable(
            onTap: disabled || isSuccess ? null : onPressed,
            child: AnimatedContainer(
              duration: motion(context, const Duration(milliseconds: 250)),
              curve: Curves.easeOutCubic,
              width: isSuccess ? 54 : constraints.maxWidth,
              height: 54,
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: isSuccess
                    ? AppColors.success
                    : disabled
                        ? AppColors.dark.withValues(alpha: 0.5)
                        : bg,
                borderRadius: BorderRadius.circular(isSuccess ? 27 : 14),
                border: Border.all(
                  color: backgroundColor != null || isSuccess
                      ? Colors.transparent
                      : AppColors.primary.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              alignment: Alignment.center,
              child: isSuccess
                  ? TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration:
                          motion(context, const Duration(milliseconds: 400)),
                      curve: const Interval(0.3, 1, curve: Curves.easeOut),
                      builder: (_, t, _) => CustomPaint(
                        size: const Size.square(30),
                        painter: CheckPainter(t),
                      ),
                    )
                  : isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        )
                      : Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTextStyles.labelMedium.copyWith(color: fg),
                        ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Outlined button ───────────────────────────────────────────────────────

class _OutlinedAppButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback? onPressed;
  final Widget? leading;
  final Color? foregroundColor;

  const _OutlinedAppButton({
    required this.label,
    required this.isLoading,
    this.onPressed,
    this.leading,
    this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final fg = foregroundColor ?? AppColors.textPrimary;

    return SizedBox(
      height: 54,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: fg,
          backgroundColor: AppColors.surface,
          side: BorderSide(
            color: foregroundColor?.withValues(alpha: 0.4) ?? AppColors.border,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
        ),
        child: isLoading
            ? SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: fg.withValues(alpha: 0.6),
                ),
              )
            : leading != null
                ? Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                          alignment: Alignment.centerLeft, child: leading!),
                      Text(label,
                          style:
                              AppTextStyles.labelMedium.copyWith(color: fg)),
                    ],
                  )
                : Text(label,
                    style: AppTextStyles.labelMedium.copyWith(color: fg)),
      ),
    );
  }
}
