/// Drop rules for the badminton and tennis court: the pickleball rules
/// ([resolveCourtDrop]) minus the drops those sports do not allow.
library;

import 'court_drag.dart';

/// Returns the action for dropping [source] on [target], or null when the drop
/// must do nothing.
///
/// Blocked on top of [resolveCourtDrop]: any drop once the match is
/// [finished]; swapping cells in singles. In tennis doubles the panel turns a
/// swap of the serving pair into handing the serve to the partner.
CourtDropAction? racketResolveDrop({
  required CourtDragSource source,
  required CourtDropTarget target,
  required int? servingTeam,
  required bool isDoubles,
  required bool isTennis,
  required bool finished,
}) {
  if (finished) return null;
  final action = resolveCourtDrop(source, target, servingTeam);
  if (action is! SwapPlaces) return action;
  return isDoubles ? action : null;
}
