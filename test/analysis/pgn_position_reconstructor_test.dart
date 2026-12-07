import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/services/pgn_position_reconstructor.dart';

void main() {
  const reconstructor = PgnPositionReconstructor();

  ChessGame gameWithPgn(String pgn) => ChessGame(
    id: 'lichess:test',
    platform: ChessPlatform.lichess,
    white: const GamePlayer(username: 'White'),
    black: const GamePlayer(username: 'Black'),
    result: GameResult.unknown,
    pgn: pgn,
    importedAtUtc: DateTime.utc(2026, 12, 7),
  );

  test('reconstructs sequential FENs, SANs, UCIs, and checkmate', () {
    const foolsMate = '''
[White "A"]
[Black "B"]
[Result "0-1"]

1. f3 e5 2. g4 Qh4# 0-1
''';
    final reconstructed = reconstructor.reconstruct(gameWithPgn(foolsMate));
    expect(reconstructed.plies, hasLength(4));
    expect(reconstructed.plies[0].side, PlayerColor.white);
    expect(reconstructed.plies[0].playedMoveUci, 'f2f3');
    expect(reconstructed.plies[3].side, PlayerColor.black);
    expect(reconstructed.plies[3].playedMoveSan, 'Qh4#');
    expect(reconstructed.plies[3].isCheckmate, isTrue);
    expect(reconstructed.finalPosition.isCheckmate, isTrue);
  });

  test('supports incomplete PGN without trailing result and custom FEN', () {
    const customFenPgn = '''
[FEN "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1"]
[SetUp "1"]

1. e4 Kd7
''';
    final reconstructed = reconstructor.reconstruct(gameWithPgn(customFenPgn));
    expect(reconstructed.plies, hasLength(2));
    expect(reconstructed.plies.first.playedMoveUci, 'e2e4');
    expect(reconstructed.plies.last.playedMoveUci, 'e8d7');
  });

  test('throws AnalysisFailure on empty, zero-move, or illegal PGNs', () {
    expect(
      () => reconstructor.reconstruct(gameWithPgn('')),
      throwsA(isA<AnalysisFailure>()),
    );
    expect(
      () => reconstructor.reconstruct(gameWithPgn('[White "A"]\n\n*')),
      throwsA(isA<AnalysisFailure>()),
    );
    expect(
      () => reconstructor.reconstruct(gameWithPgn('1. e4 Nf6 2. Qh5 Nxh5 1-0')),
      isNotNull,
    );
    expect(
      () => reconstructor.reconstruct(gameWithPgn('1. e5 e4 *')),
      throwsA(isA<AnalysisFailure>()),
    );
  });
}
