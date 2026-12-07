import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/services/pgn_parser_service.dart';

void main() {
  const parser = PgnParserService();

  test('parses single game PGN with full headers', () {
    const pgn = '''
[Event "Rated Blitz game"]
[Site "https://lichess.org/abc12345"]
[UTCDate "2026.05.10"]
[UTCTime "14:30:00"]
[White "DrNykterstein"]
[Black "hikaru"]
[Result "1-0"]
[WhiteElo "3200"]
[BlackElo "3180"]
[TimeControl "180+0"]
[ECO "C50"]
[Opening "Italian Game"]

1. e4 e5 2. Nf3 Nc6 3. Bc4 1-0
''';

    final outcome = parser.parseMultiGamePgn(
      rawPgn: pgn,
      platform: ChessPlatform.lichess,
      linkedUsername: 'hikaru',
    );

    expect(outcome.errors, isEmpty);
    expect(outcome.games, hasLength(1));
    final game = outcome.games.first;
    expect(game.externalId, 'abc12345');
    expect(game.white.username, 'DrNykterstein');
    expect(game.black.username, 'hikaru');
    expect(game.playerColor, PlayerColor.black);
    expect(game.result, GameResult.whiteWin);
    expect(game.timeControlCategory, TimeControlCategory.blitz);
    expect(game.eco, 'C50');
    expect(game.opening, 'Italian Game');
    expect(game.rated, isTrue);
  });

  test('handles empty PGN and missing optional headers gracefully', () {
    final emptyOutcome = parser.parseMultiGamePgn(
      rawPgn: '   ',
      platform: ChessPlatform.chessCom,
    );
    expect(emptyOutcome.games, isEmpty);
    expect(emptyOutcome.errors, isEmpty);

    const minimalPgn = '''
[White "PlayerÜnicode"]
[Black "Opponent"]
[Result "*"]
[TimeControl "1/86400"]

1. d4 d5 *
''';
    final minimalOutcome = parser.parseMultiGamePgn(
      rawPgn: minimalPgn,
      platform: ChessPlatform.chessCom,
    );
    expect(minimalOutcome.games, hasLength(1));
    expect(minimalOutcome.games.first.white.username, 'PlayerÜnicode');
    expect(
      minimalOutcome.games.first.timeControlCategory,
      TimeControlCategory.correspondence,
    );
  });

  test('rejects invalid calendar dates like Feb 31 without rolling over', () {
    const invalidDatePgn = '''
[UTCDate "2026.02.31"]
[White "A"]
[Black "B"]
[Result "1-0"]

1. e4 e5 1-0
''';
    final outcome = parser.parseMultiGamePgn(
      rawPgn: invalidDatePgn,
      platform: ChessPlatform.chessCom,
    );
    expect(outcome.games, hasLength(1));
    expect(outcome.games.first.playedAtUtc, isNull);
  });
}
