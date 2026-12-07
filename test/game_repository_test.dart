import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';

void main() {
  test('ChessGame deterministic ID deduplicates identical external IDs', () {
    final id1 = ChessGame.buildDeterministicId(
      platform: ChessPlatform.lichess,
      externalId: 'abc123',
      whiteUsername: 'a',
      blackUsername: 'b',
      pgn: '1. e4 e5',
    );
    final id2 = ChessGame.buildDeterministicId(
      platform: ChessPlatform.lichess,
      externalId: 'abc123',
      whiteUsername: 'a',
      blackUsername: 'b',
      pgn: '1. e4 e5',
    );
    expect(id1, equals(id2));
  });

  test(
    'fallback FNV-1a IDs are deterministic and distinguish different games',
    () {
      final a = ChessGame.buildDeterministicId(
        platform: ChessPlatform.chessCom,
        whiteUsername: 'alice',
        blackUsername: 'bob',
        playedAtUtc: DateTime.utc(2026, 5, 1),
        timeControl: '180+0',
        pgn: '1. e4 e5 1-0',
      );
      final aAgain = ChessGame.buildDeterministicId(
        platform: ChessPlatform.chessCom,
        whiteUsername: 'Alice',
        blackUsername: 'BOB',
        playedAtUtc: DateTime.utc(2026, 5, 1),
        timeControl: '180+0',
        pgn: '  1. e4 e5 1-0  ',
      );
      final b = ChessGame.buildDeterministicId(
        platform: ChessPlatform.chessCom,
        whiteUsername: 'alice',
        blackUsername: 'bob',
        playedAtUtc: DateTime.utc(2026, 5, 1),
        timeControl: '180+0',
        pgn: '1. d4 d5 0-1',
      );

      expect(a, startsWith('chessCom:fp_'));
      expect(a, equals(aAgain));
      expect(a, isNot(equals(b)));
    },
  );

  test('ChessGame serializes and deserializes cleanly', () {
    final game = ChessGame(
      id: 'chessCom:12345',
      platform: ChessPlatform.chessCom,
      externalId: '12345',
      white: const GamePlayer(username: 'hikaru', rating: 3200),
      black: const GamePlayer(username: 'daniel', rating: 3100),
      result: GameResult.whiteWin,
      playedAtUtc: DateTime.utc(2026, 5, 1, 12, 0),
      timeControl: '180+0',
      timeControlCategory: TimeControlCategory.blitz,
      rated: true,
      opening: 'Sicilian Defense',
      eco: 'B20',
      playerColor: PlayerColor.white,
      pgn: '1. e4 c5 1-0',
      importedAtUtc: DateTime.utc(2026, 5, 2, 8, 0),
    );

    final decoded = ChessGame.fromJsonString(game.toJsonString());
    expect(decoded.id, game.id);
    expect(decoded.white.username, 'hikaru');
    expect(decoded.result, GameResult.whiteWin);
    expect(decoded.playerColor, PlayerColor.white);
  });
}
