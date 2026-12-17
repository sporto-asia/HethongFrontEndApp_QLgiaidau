import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Awarding the win before any point: there is no score to send, so the
/// organizer picks the operation instead. Returns `WALKOVER` (Bỏ cuộc),
/// `NO_SHOW` (Không có mặt) or null when cancelled.
Future<String?> showForceWinNoScoreDialog(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(l10n.liveForceWinTitle),
      content: Text(l10n.liveForceWinNoScore),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l10n.commonCancel),
        ),
        for (final (action, label) in [
          ('WALKOVER', l10n.opsWalkover),
          ('NO_SHOW', l10n.opsNoShow),
        ])
          FilledButton(
            key: ValueKey('force-win-$action'),
            onPressed: () => Navigator.pop(ctx, action),
            child: Text(label),
          ),
      ],
    ),
  );
}
