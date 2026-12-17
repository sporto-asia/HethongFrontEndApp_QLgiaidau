import 'package:app_quanly_giaidau/core/config/app_theme.dart';
import 'package:app_quanly_giaidau/core/di/repository_providers.dart';
import 'package:app_quanly_giaidau/domain/entities/tournament.dart';
import 'package:app_quanly_giaidau/domain/repositories/tournament_management_repository.dart';
import 'package:app_quanly_giaidau/domain/repositories/tournament_repository.dart';
import 'package:app_quanly_giaidau/features/tournament/widgets/division_editor_sheet.dart';
import 'package:app_quanly_giaidau/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mock repository quản lý giải: ghi lại payload tạo/sửa hạng mục.
class _MgmtRepo implements TournamentManagementRepository {
  final created = <Map<String, dynamic>>[];
  final updated = <({String id, Map<String, dynamic> payload})>[];

  @override
  Future<Map<String, dynamic>> createDivision(
    String id,
    Map<String, dynamic> payload,
  ) async {
    created.add(Map<String, dynamic>.of(payload));
    return {'id': 'new-1', ...payload};
  }

  @override
  Future<Map<String, dynamic>> updateDivision(
    String divisionId,
    Map<String, dynamic> payload,
  ) async {
    updated.add((id: divisionId, payload: Map<String, dynamic>.of(payload)));
    return {'id': divisionId, ...payload};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Mock repository giải đấu: ghi lại lần vá roundConfig của stage Swiss.
class _StageRepo implements ITournamentRepository {
  final stagePatches = <({String stageId, Map<String, dynamic> roundConfig})>[];

  @override
  Future<void> updateStageRoundConfig(
    String tournamentId,
    String stageId,
    Map<String, dynamic> roundConfig,
  ) async {
    stagePatches.add((
      stageId: stageId,
      roundConfig: Map<String, dynamic>.of(roundConfig),
    ));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Tournament _tournament() => Tournament.fromJson({
  'name': 'City Pickleball Cup',
  'sport': 'pickleball',
  'format': 'doubles',
  'bracketType': 'single_elimination',
  'status': 'REGISTRATION',
  'maxTeams': 32,
  'entryFee': '50000',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
}, 'tournament-1');

/// Trang chủ có nút mở sheet: sheet chạy trong modal route thật nên các nút
/// bấm được như chạy thật (pattern chung của các sheet test trong repo).
/// Tham số mở sheet do `openSheet` tự chốt (tạo mới hay sửa, có khoá không).
Widget _app(
  _MgmtRepo mgmt,
  _StageRepo stage,
  Future<bool?> Function(BuildContext context) openSheet,
) => ProviderScope(
  overrides: [
    tournamentManagementRepositoryProvider.overrideWithValue(mgmt),
    tournamentRepositoryProvider.overrideWithValue(stage),
  ],
  child: MaterialApp(
    theme: AppTheme.darkTheme,
    locale: const Locale('vi'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            key: const ValueKey('open-sheet'),
            onPressed: () => openSheet(
              context,
            ).then((_) {}), // kết quả kiểm qua repository mock
            child: const Text('Mở sheet'),
          ),
        ),
      ),
    ),
  ),
);

Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.tap(find.byKey(const ValueKey('open-sheet')));
  await tester.pumpAndSettle();
}

Map<String, dynamic> _playoffDivision({
  int participants = 11,
  Map<String, dynamic>? oddEntry,
}) => {
  'id': 'div-po',
  'name': 'Đôi nam',
  'matchType': 'DOUBLES',
  'genderRestriction': 'MALE',
  'bracketType': 'PLAYOFF_KNOCKOUT',
  'maxParticipants': 16,
  'roundConfig': {'playoffFinalBestOf': 3, 'playoffOddEntry': ?oddEntry},
  '_count': {'participants': participants},
};

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  await tester.ensureVisible(find.byKey(ValueKey(key)));
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) =>
    _tapKey(tester, 'division-editor-save');

Future<void> _openStage(WidgetTester tester) =>
    _tapKey(tester, 'division-editor-section-stage');

void main() {
  // TC-APP-BANG3-08
  testWidgets('editing a PLAYOFF division keeps its format and settings', (
    tester,
  ) async {
    _tall(tester);
    final mgmt = _MgmtRepo();
    await _open(
      tester,
      _app(
        mgmt,
        _StageRepo(),
        (context) => DivisionEditorSheet.show(
          context,
          tournament: _tournament(),
          division: _playoffDivision(
            oddEntry: {
              'mode': 'GROUP',
              'first': 'KNOCKOUT',
              'second': 'PLAYOFF',
              'legs': 2,
            },
          ),
        ),
      ),
    );

    await _save(tester);

    final payload = mgmt.updated.single.payload;
    expect(payload['bracketType'], 'PLAYOFF_KNOCKOUT');
    final roundConfig = payload['roundConfig'] as Map<String, dynamic>;
    expect(roundConfig['playoffFinalBestOf'], 3);
    expect(roundConfig['playoffOddEntry'], {
      'mode': 'GROUP',
      'first': 'KNOCKOUT',
      'second': 'PLAYOFF',
      'legs': 2,
    });
  });

  testWidgets('"Như cũ" on edit sends null so the Backend drops the setting', (
    tester,
  ) async {
    _tall(tester);
    final mgmt = _MgmtRepo();
    await _open(
      tester,
      _app(
        mgmt,
        _StageRepo(),
        (context) => DivisionEditorSheet.show(
          context,
          tournament: _tournament(),
          division: _playoffDivision(
            oddEntry: {
              'mode': 'GROUP',
              'first': 'KNOCKOUT',
              'second': 'PLAYOFF',
            },
          ),
        ),
      ),
    );
    await _openStage(tester);
    await _tapKey(tester, 'odd-entry-mode-LEGACY');
    await _save(tester);

    final roundConfig =
        mgmt.updated.single.payload['roundConfig'] as Map<String, dynamic>;
    expect(roundConfig.containsKey('playoffOddEntry'), isTrue);
    expect(roundConfig['playoffOddEntry'], isNull);
  });

  testWidgets('Bảng 3 preselects the suggestion and shows the outcome line', (
    tester,
  ) async {
    _tall(tester);
    final mgmt = _MgmtRepo();
    await _open(
      tester,
      _app(
        mgmt,
        _StageRepo(),
        (context) => DivisionEditorSheet.show(
          context,
          tournament: _tournament(),
          division: _playoffDivision(participants: 22),
        ),
      ),
    );
    await _openStage(tester);
    expect(find.text('Đội lẻ'), findsOneWidget);
    expect(find.text('Thể thức chung kết'), findsOneWidget);
    await _tapKey(tester, 'odd-entry-mode-GROUP');

    expect(find.text('Gợi ý'), findsOneWidget);
    expect(find.text('→ 16 đội vào loại trực tiếp · 33 trận'), findsOneWidget);

    await _tapKey(tester, 'odd-entry-legs-2');
    await _save(tester);
    final roundConfig =
        mgmt.updated.single.payload['roundConfig'] as Map<String, dynamic>;
    expect(roundConfig['playoffOddEntry'], {
      'mode': 'GROUP',
      'groups': 2,
      'first': 'KNOCKOUT',
      'second': 'KNOCKOUT',
      'legs': 2,
    });
  });

  testWidgets('a group count with the wrong parity shows the warning', (
    tester,
  ) async {
    _tall(tester);
    await _open(
      tester,
      _app(
        _MgmtRepo(),
        _StageRepo(),
        (context) => DivisionEditorSheet.show(
          context,
          tournament: _tournament(),
          division: _playoffDivision(
            oddEntry: {
              'mode': 'GROUP',
              'groups': 2,
              'first': 'KNOCKOUT',
              'second': 'PLAYOFF',
            },
          ),
        ),
      ),
    );
    await _openStage(tester);
    expect(
      find.text(
        'Số bảng phải cùng chẵn lẻ với số đội (11) và mỗi bảng cần 3 đội.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('→ '), findsNothing);
    expect(find.text('Dùng gợi ý'), findsOneWidget);
  });

  testWidgets('a new division can pick PLAYOFF + Loại trực tiếp', (
    tester,
  ) async {
    _tall(tester);
    final mgmt = _MgmtRepo();
    await _open(
      tester,
      _app(
        mgmt,
        _StageRepo(),
        (context) =>
            DivisionEditorSheet.show(context, tournament: _tournament()),
      ),
    );
    await _tapKey(tester, 'division-editor-bracket-PLAYOFF_KNOCKOUT');
    await _save(tester);

    final payload = mgmt.created.single;
    expect(payload['bracketType'], 'PLAYOFF_KNOCKOUT');
    final roundConfig = payload['roundConfig'] as Map<String, dynamic>;
    expect(roundConfig['playoffFinalBestOf'], 1);
    expect(roundConfig.containsKey('playoffOddEntry'), isFalse);
  });

  // Rule update 2026-12-17 (Backend #31): rank 1 always goes straight in.
  testWidgets(
    'rank 1 is fixed straight in; an old PLAYOFF value saves KNOCKOUT',
    (tester) async {
      _tall(tester);
      final mgmt = _MgmtRepo();
      await _open(
        tester,
        _app(
          mgmt,
          _StageRepo(),
          (context) => DivisionEditorSheet.show(
            context,
            tournament: _tournament(),
            division: _playoffDivision(
              oddEntry: {
                'mode': 'GROUP',
                'first': 'PLAYOFF',
                'second': 'PLAYOFF',
              },
            ),
          ),
        ),
      );
      await _openStage(tester);
      expect(find.text('Nhất: Vào thẳng'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('odd-entry-first-KNOCKOUT')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('odd-entry-first-PLAYOFF')),
        findsNothing,
      );
      await _save(tester);
      final roundConfig =
          mgmt.updated.single.payload['roundConfig'] as Map<String, dynamic>;
      expect(roundConfig['playoffOddEntry'], {
        'mode': 'GROUP',
        'first': 'KNOCKOUT',
        'second': 'PLAYOFF',
      });
    },
  );
}
