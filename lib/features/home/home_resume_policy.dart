import '../tracking/work_session_models.dart';
import 'package:flutter/foundation.dart';

enum HomeResumeRefresh { available, route, none }

HomeResumeRefresh homeResumeRefreshForTab(int tabIndex) {
  return switch (tabIndex) {
    0 => HomeResumeRefresh.available,
    1 => HomeResumeRefresh.route,
    _ => HomeResumeRefresh.none,
  };
}

bool shouldConnectOrderHub({
  required bool authenticated,
  required DeliveryWorkSession? workSession,
  DateTime? nowUtc,
}) {
  if (kIsWeb) return authenticated;
  if (!authenticated || workSession == null || !workSession.isActive) {
    return false;
  }
  return (nowUtc ?? DateTime.now().toUtc()).isBefore(workSession.autoCloseAt);
}

/// Reuse the reconnect recovery when it already covers route and routing reads.
/// Without recovery, refresh both once and only read preparation on the
/// available tab. Invalidation-driven follow-ups remain the notifiers' job.
Future<void> refreshHomeAfterResume({
  required int tabIndex,
  required Future<void>? catchUp,
  required Future<void> Function() refreshRoute,
  required Future<void> Function() refreshRouting,
  required Future<void> Function() refreshAvailable,
}) async {
  if (catchUp != null) {
    await catchUp;
    return;
  }
  await Future.wait([
    refreshRoute(),
    refreshRouting(),
    if (homeResumeRefreshForTab(tabIndex) == HomeResumeRefresh.available)
      refreshAvailable(),
  ]);
}
