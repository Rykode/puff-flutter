/// A toast leaving: as it goes its room closes, so the others slide together.
library;

import 'presence.dart';

/// How far a toast's room has closed, 0 to 1. Its clock comes from
/// [PuffPresenceBuilder] under a [PuffPresence] of the toast kind.
double puffToastCollapse(PuffPresenceClock? clock) {
  if (clock == null || !clock.exiting) {
    return 0;
  }
  return PuffPresenceSpecs.toastLeave.progress(clock.time);
}
