import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// Placeholder block shown while real content loads.
///
/// A still shape rather than a spinner: it reserves the space the content will
/// occupy, so the layout doesn't jump when data lands.
class SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  /// Renders light-on-dark, for skeletons sitting on the dark header.
  final bool onDark;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.08) : AppColors.border,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
