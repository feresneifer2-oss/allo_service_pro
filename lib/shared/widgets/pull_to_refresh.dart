import 'package:flutter/material.dart';

import 'package:allo_service_pro/core/realtime/foreground_refresh.dart';

/// Pull-to-refresh around a list, or around an empty state ([fill]).
class PullToRefresh extends StatelessWidget {
  const PullToRefresh({super.key, required this.child, this.fill = false});

  final Widget child;

  /// True when [child] does not scroll by itself.
  final bool fill;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: ForegroundRefresh.run,
      child: !fill
          ? child
          : LayoutBuilder(
              builder: (_, constraints) => SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: SizedBox(
                  height: constraints.maxHeight,
                  width: double.infinity,
                  child: child,
                ),
              ),
            ),
    );
  }
}
