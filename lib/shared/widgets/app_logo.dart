import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

/// THE NET's logo mark. The source artwork is solid white on a transparent
/// background, so it reads as-is on brand-colored surfaces (e.g. the splash
/// gradient) — pass [color] to recolor it (e.g. `AppColors.primary`) when
/// placing it on a light surface such as an app bar or the login screen.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 48, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      AppConstants.logoAssetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      color: color,
      colorBlendMode: color != null ? BlendMode.srcIn : null,
    );
  }
}
