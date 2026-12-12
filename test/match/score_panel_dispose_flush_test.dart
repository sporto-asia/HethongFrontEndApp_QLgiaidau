import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:app_quanly_giaidau/domain/repositories/match_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'score_sync_test_support.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test('TC-SYNC-06 a point tapped inside the coalescing window is written '
      'when the referee leaves the screen', () async {
    final repo = RecordingMatchRepository();
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    opened.panel.rallyAddPoint(true);
    await closeSyncPanel(container, opened.panelSub);
    await wait(100);

    expect(repo.writes, isNotEmpty);
    expect(repo.writes.last.live, '2-0');
  });

  test('TC-SYNC-07 a point tapped while a write is in flight is sent after '
      'the screen is closed', () async {
    final repo = RecordingMatchRepository();
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    await wait(300); // the 1-0 write is now waiting for the server
    opened.panel.rallyAddPoint(true);
    await closeSyncPanel(container, opened.panelSub);
    gate.complete();
    await wait(100);

    expect(repo.writes.map((w) => w.live), ['1-0', '2-0']);
    expect(repo.maxInFlight, 1);
  });

  test('TC-SYNC-08 the first point of a scheduled match is written even when '
      'the screen closes while the match is starting', () async {
    final repo = RecordingMatchRepository()..startGate = Completer<void>();
    final container = syncContainer(repo, () => syncMatch(status: 'SCHEDULED'));
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    await wait(300); // the start request is in flight
    await closeSyncPanel(container, opened.panelSub);
    repo.startGate!.complete();
    await wait(100);

    expect(repo.starts, 1);
    expect(repo.writes.map((w) => w.live), ['1-0']);
  });

  test('TC-SYNC-09 a football goal still waiting to be sent is written when '
      'the screen closes', () async {
    final repo = RecordingMatchRepository();
    final container = syncContainer(
      repo,
      () => syncMatch(sportKey: 'football'),
    );
    final opened = await openSyncPanel(container);

    expect(opened.panel.footballAddGoal(true), isNull);
    await closeSyncPanel(container, opened.panelSub);
    await wait(100);

    expect(repo.writes, hasLength(1));
    final football = repo.writes.single.extras!['football'] as Map;
    expect(football['team1Goals'], 1);
  });

  test('TC-SYNC-10 pending points are written at once when the app goes to '
      'the background', () async {
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    final repo = RecordingMatchRepository();
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    opened.panel.rallyAddPoint(true);
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await wait(20);

    expect(repo.writes, isNotEmpty);
    expect(repo.writes.last.live, '2-0');
    await closeSyncPanel(container, opened.panelSub);
  });

  const conflict = ScoreWriteException(
    'Điểm đã thay đổi từ thiết bị khác.',
    statusCode: 409,
  );
  const timeout = ScoreWriteException('Connection timed out', transient: true);

  test('TC-SYNC-13 a write refused with 409 after the screen was closed is '
      'not sent again over the newer server score', () async {
    final repo = RecordingMatchRepository();
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;
    var server = syncMatch();
    final container = syncContainer(repo, () => server);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    await wait(20);
    await closeSyncPanel(container, opened.panelSub);
    // The reopened panel wrote a newer score first.
    server = syncMatch(p2: 1, revision: 6);
    gate.completeError(conflict);
    await wait(200);

    expect(repo.writes, hasLength(1));
  });

  test('TC-SYNC-14 a failed write is not retried after the screen was closed '
      'once the server score has moved on', () async {
    final repo = RecordingMatchRepository();
    var calls = 0;
    repo.onWrite = (_) async {
      if (calls++ == 0) throw timeout;
    };
    var server = syncMatch();
    final container = syncContainer(repo, () => server);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    await wait(50); // failed once, waiting to retry
    server = syncMatch(p2: 1, revision: 6);
    await closeSyncPanel(container, opened.panelSub);
    await wait(200);

    expect(repo.writes, hasLength(1));
  });

  test('TC-SYNC-14b a failed write is still retried after the screen was '
      'closed while the server score is unchanged', () async {
    final repo = RecordingMatchRepository();
    var calls = 0;
    repo.onWrite = (_) async {
      if (calls++ == 0) throw timeout;
    };
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true);
    await wait(50);
    await closeSyncPanel(container, opened.panelSub);
    await wait(200);

    expect(repo.writes.map((w) => w.live), ['1-0', '1-0']);
  });

  test('TC-SYNC-15 undo back to 0-0 while the first write is in flight is '
      'written after the screen is closed', () async {
    final repo = RecordingMatchRepository();
    final gate = Completer<void>();
    repo.onWrite = (_) => gate.future;
    final container = syncContainer(repo, syncMatch);
    final opened = await openSyncPanel(container);

    opened.panel.rallyAddPoint(true); // 1-0 is held by the gate
    expect(opened.panel.racketUndoStep(), isTrue);
    await closeSyncPanel(container, opened.panelSub);
    gate.complete();
    await wait(100);

    expect(repo.writes.map((w) => w.live), ['1-0', '0-0']);
  });

  test('TC-SYNC-16 a football write that timed out is sent again without '
      'another tap', () async {
    final repo = RecordingMatchRepository();
    var calls = 0;
    repo.onWrite = (_) async {
      if (calls++ == 0) throw timeout;
    };
    final container = syncContainer(
      repo,
      () => syncMatch(sportKey: 'football'),
    );
    final opened = await openSyncPanel(container);

    expect(opened.panel.footballAddGoal(true), isNull);
    await wait(1100);

    expect(repo.writes, hasLength(2));
    final football = repo.writes.last.extras!['football'] as Map;
    expect(football['team1Goals'], 1);
    await closeSyncPanel(container, opened.panelSub);
  });
}
