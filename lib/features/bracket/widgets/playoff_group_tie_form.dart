import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Saves the organizer order of a tied group: `DRAW` or `MINI_ROUND_ROBIN`
/// plus participant IDs as TV1, TV2, eliminated.
typedef PlayoffGroupTieConfirm =
    Future<void> Function(String method, List<String> order);

/// Port of Web `PlayoffGroupTieForm`: method plus one pick per rank.
class PlayoffGroupTieForm extends StatefulWidget {
  const PlayoffGroupTieForm({
    super.key,
    required this.teamIds,
    required this.names,
    required this.onConfirm,
    this.rankLabels = const ['TV1', 'TV2'],
  });

  /// The group's teams in draw order.
  final List<String> teamIds;
  final Map<String, String> names;
  final PlayoffGroupTieConfirm onConfirm;

  /// Slot labels of rank 1 and rank 2 as on the bracket (W12 / L12).
  final List<String> rankLabels;

  @override
  State<PlayoffGroupTieForm> createState() => _PlayoffGroupTieFormState();
}

class _PlayoffGroupTieFormState extends State<PlayoffGroupTieForm> {
  String? _method;
  late List<String?> _order = List.filled(widget.teamIds.length, null);
  bool _saving = false;
  bool _saveError = false;

  bool get _complete =>
      _method != null &&
      _order.every((id) => id != null) &&
      _order.toSet().length == _order.length;

  Future<void> _confirm() async {
    final method = _method;
    if (method == null || !_complete || _saving) return;
    setState(() {
      _saving = true;
      _saveError = false;
    });
    try {
      await widget.onConfirm(method, [for (final id in _order) id!]);
    } on Object {
      if (mounted) setState(() => _saveError = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = context.colors;
    String rankLabel(int i) => i < widget.rankLabels.length
        ? widget.rankLabels[i]
        : l10n.bang3Eliminated;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: const ValueKey('bang3-tie-method'),
          initialValue: _method,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.bang3Method,
            isDense: true,
          ),
          items: [
            DropdownMenuItem(value: 'DRAW', child: Text(l10n.bang3DrawMethod)),
            DropdownMenuItem(
              value: 'MINI_ROUND_ROBIN',
              child: Text(l10n.bang3MiniMethod),
            ),
          ],
          onChanged: _saving ? null : (v) => setState(() => _method = v),
        ),
        for (var i = 0; i < _order.length; i++) ...[
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: ValueKey('bang3-tie-rank-$i'),
            initialValue: _order[i],
            isExpanded: true,
            decoration: InputDecoration(labelText: rankLabel(i), isDense: true),
            items: [
              for (final id in widget.teamIds)
                DropdownMenuItem(
                  value: id,
                  enabled: !_order.asMap().entries.any(
                    (e) => e.value == id && e.key != i,
                  ),
                  child: Text(
                    widget.names[id] ?? l10n.playoff_slotNA,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _saving
                ? null
                : (v) => setState(() {
                    _order = [
                      for (var j = 0; j < _order.length; j++)
                        j == i ? v : _order[j],
                    ];
                  }),
          ),
        ],
        if (_saveError) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              l10n.bang3OrderError,
              style: TextStyle(color: colors.error, fontSize: 13),
            ),
          ),
        ],
        const SizedBox(height: 10),
        FilledButton(
          onPressed: _complete && !_saving ? _confirm : null,
          child: Text(l10n.bang3ConfirmOrder),
        ),
      ],
    );
  }
}
