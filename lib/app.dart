import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/routing/app_router.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_theme.dart';

/// Max content width on web, roughly a large phone.
const double _webMaxWidth = 480;

class TnetTrackApp extends ConsumerWidget {
  const TnetTrackApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
      // The screens are mobile-first, so on web keep them at phone width
      // instead of stretching across a desktop browser window.
      builder: kIsWeb
          ? (context, child) => ColoredBox(
                color: AppColors.border,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: _webMaxWidth),
                    child: child,
                  ),
                ),
              )
          : null,
    );
  }
}
