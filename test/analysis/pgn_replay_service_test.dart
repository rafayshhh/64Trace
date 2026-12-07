import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/data/models/chess_game.dart';
import 'package:trace64/data/models/game_player.dart';
import 'package:trace64/data/models/game_result.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/features/analysis/exceptions/pgn_replay_exceptions.dart';
import 'package:trace64/features/analysis/models/game_position_sequence.dart';
import 'package:trace64/features/analysis/services/pgn_replay_service.dart';

void main() {
  const replayService = PgnReplayService();

  ChessGame gameWithPgn(String pgn, {String id = 'lichess:phase2_test'}) =>
      ChessGame(
        id: id,
        platform: ChessPlatform.lichess,
        white: const GamePlayer(username: 'Alice', rating: 1750),
        black: const GamePlayer(username: 'Bob', rating: 1740),
        result: GameResult.unknown,
        pgn: pgn,
        importedAtUtc: DateTime.utc(2026, 12, 7),
      );

  group('PgnReplayService valid games & position flags', () {
    test('replays a short standard game with initial position, captures, checks, and checkmate', () {
      const pgn = '''
[Event "Short Tactics"]
[White "Alice"]
[Black "Bob"]
[Result "1-0"]

1. e4 e5 2. Qh5 Nc6 3. Bc4 Nf6 4. Qxf7# 1-0
''';
      final seq = replayService.replayGame(gameWithPgn(pgn, id: 'game:short'));

      expect(seq.gameId, 'game:short');
      expect(seq.totalHalfMoves, 7);
      expect(seq.positions, hasLength(8));
      expect(seq.validationStatus, ReplayValidationStatus.valid);
      expect(seq.warnings, isEmpty);
      expect(seq.isFinalCheckmate, isTrue);
      expect(seq.isFinalTerminal, isTrue);

      final initial = seq.positions[0];
      expect(initial.positionIndex, 0);
      expect(initial.moveNumber, 1);
      expect(initial.sideToMove, PlayerColor.white);
      expect(initial.playedBy, isNull);
      expect(initial.sanNotation, isNull);
      expect(initial.uciNotation, isNull);
      expect(initial.isInitial, isTrue);
      expect(initial.isFinal, isFalse);
      expect(
        initial.fen,
        'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
      );

      final ply1 = seq.positions[1];
      expect(ply1.positionIndex, 1);
      expect(ply1.moveNumber, 1);
      expect(ply1.playedBy, PlayerColor.white);
      expect(ply1.sideToMove, PlayerColor.black);
      expect(ply1.sanNotation, 'e4');
      expect(ply1.uciNotation, 'e2e4');
      expect(ply1.isCapture, isFalse);
      expect(ply1.isCheck, isFalse);
      expect(ply1.isPromotion, isFalse);

      final last = seq.positions[7];
      expect(last.positionIndex, 7);
      expect(last.moveNumber, 4);
      expect(last.playedBy, PlayerColor.white);
      expect(last.sideToMove, PlayerColor.black);
      expect(last.sanNotation, 'Qxf7#');
      expect(last.uciNotation, 'h5f7');
      expect(last.isCapture, isTrue);
      expect(last.isCheck, isTrue);
      expect(last.isPromotion, isFalse);
      expect(last.isFinal, isTrue);
    });

    test('detects en passant capture and pawn promotion flags', () {
      const epAndPromoPgn = '''
[FEN "8/3P1k2/8/4pP2/8/8/8/4K3 w - e6 0 1"]
[SetUp "1"]

1. fxe6+ Kf8 2. d8=Q+ 1-0
''';
      final seq = replayService.replayPgn(epAndPromoPgn, gameId: 'ep_promo');
      expect(seq.totalHalfMoves, 3);
      expect(seq.positions, hasLength(4));

      // 1. fxe6+ is an en passant capture AND delivers check
      expect(seq.positions[1].sanNotation, 'fxe6+');
      expect(seq.positions[1].isCapture, isTrue);
      expect(seq.positions[1].isCheck, isTrue);
      expect(seq.positions[1].isPromotion, isFalse);

      // 2. d8=Q+ is a promotion AND delivers check
      expect(seq.positions[3].sanNotation, 'd8=Q+');
      expect(seq.positions[3].uciNotation, 'd7d8q');
      expect(seq.positions[3].isPromotion, isTrue);
      expect(seq.positions[3].isCheck, isTrue);
      expect(seq.positions[3].isCapture, isFalse);
    });

    test('replays a longer 40+ half-move PGN with consistent indexing and move numbers', () {
      const ruyLopezMorphy = '''
[Event "Long Game"]
[Site "https://lichess.org/long123"]
[White "Alice"]
[Black "Bob"]
[Result "*"]

1. e4 e5 2. Nf3 Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O Be7 6. Re1 b5 7. Bb3 d6
8. c3 O-O 9. h3 Na5 10. Bc2 c5 11. d4 Qc7 12. Nbd2 Nc6 13. dxc5 dxc5
14. Nf1 Be6 15. Ne3 Rad8 16. Qe2 g6 17. Ng5 Bc8 18. Ng4 Nxg4 19. hxg4 c4
20. Qf3 f6 21. Nh3 *
''';
      final seq = replayService.replayGame(gameWithPgn(ruyLopezMorphy));

      expect(seq.totalHalfMoves, 41);
      expect(seq.positions, hasLength(42));
      for (var i = 0; i < seq.positions.length; i++) {
        expect(seq.positions[i].positionIndex, i);
      }
      expect(seq.positions.last.moveNumber, 21);
      expect(seq.positions.last.playedBy, PlayerColor.white);
      expect(seq.positions.last.sanNotation, 'Nh3');
      expect(seq.positions.last.sideToMove, PlayerColor.black);
      expect(seq.positions.last.isFinal, isTrue);
    });

    test(
      'supports comments, NAGs, and nested variations while flagging warnings',
      () {
        const annotatedPgn = '''
{ Game opening note }
1. e4! { Best by test } c5?! (1... e5 2. Nf3 { King's pawn symmetry } Nc6)
2. Nf3 \$1 d6 (2... Nc6 3. d4 cxd4) 3. d4 cxd4 *
''';
        final seq = replayService.replayPgn(annotatedPgn, gameId: 'annotated');

        expect(seq.totalHalfMoves, 6);
        expect(seq.positions.map((p) => p.sanNotation).skip(1).toList(), [
          'e4',
          'c5',
          'Nf3',
          'd6',
          'd4',
          'cxd4',
        ]);
        expect(seq.positions[1].nags, contains(1));
        expect(seq.positions[1].comments, contains('Best by test'));
        expect(seq.positions[2].nags, contains(6));
        expect(seq.positions[2].hasVariations, isTrue);
        expect(seq.validationStatus, ReplayValidationStatus.validWithWarnings);
        expect(seq.warnings, isNotEmpty);
      },
    );

    test('supports custom starting FEN where Black starts on move 15', () {
      const customBlackStart = '''
[FEN "r1bq1rk1/pppp1ppp/2n2n2/2b1p3/2B1P3/2NP1N2/PPP2PPP/R1BQ1RK1 b - - 2 15"]
[SetUp "1"]

15... d6 16. Bg5 Be6 *
''';
      final seq = replayService.replayPgn(
        customBlackStart,
        gameId: 'custom_fen',
      );

      expect(seq.startingFen, contains(' b - - 2 15'));
      expect(seq.positions[0].sideToMove, PlayerColor.black);
      expect(seq.positions[0].moveNumber, 15);
      expect(seq.positions[1].moveNumber, 15);
      expect(seq.positions[1].playedBy, PlayerColor.black);
      expect(seq.positions[1].sanNotation, 'd6');
      expect(seq.positions[2].moveNumber, 16);
      expect(seq.positions[2].playedBy, PlayerColor.white);
      expect(seq.positions[2].sanNotation, 'Bg5');
    });
  });

  group('PgnReplayService error handling', () {
    test('rejects missing or zero-move PGN with MissingPgnException', () {
      expect(
        () => replayService.replayGame(gameWithPgn('')),
        throwsA(isA<MissingPgnException>()),
      );
      expect(
        () => replayService.replayGame(
          gameWithPgn('[White "A"]\n[Black "B"]\n\n*'),
        ),
        throwsA(isA<MissingPgnException>()),
      );
    });

    test(
      'rejects malformed tokens, unclosed comments, and unbalanced variations',
      () {
        expect(
          () => replayService.replayPgn('1. e4 zzz99 e5 *'),
          throwsA(isA<InvalidPgnException>()),
        );
        expect(
          () => replayService.replayPgn('1. e4 { unclosed comment e5 *'),
          throwsA(isA<InvalidPgnException>()),
        );
        expect(
          () => replayService.replayPgn('1. e4 (1... e5 2. Nf3 *'),
          throwsA(isA<InvalidPgnException>()),
        );
      },
    );

    test('rejects invalid starting FEN with InvalidStartingFenException', () {
      const badFenPgn = '''
[FEN "8/8/8/8/8/8/8/8 w - - 0 1"]
[SetUp "1"]

1. e4 *
''';
      expect(
        () => replayService.replayPgn(badFenPgn),
        throwsA(isA<InvalidStartingFenException>()),
      );
    });

    test('rejects unsupported chess variants cleanly', () {
      const variantPgn = '''
[Variant "Crazyhouse"]
[White "A"]
[Black "B"]

1. e4 e5 *
''';
      expect(
        () => replayService.replayPgn(variantPgn),
        throwsA(
          allOf(isA<UnsupportedVariantException>(), isA<PgnReplayException>()),
        ),
      );
    });

    test('reports structured IllegalMoveException identifying failing move and ply', () {
      expect(
        () => replayService.replayPgn('1. e4 e5 2. Ke2 Qxe4 *'),
        throwsA(
          predicate<Object>(
            (e) =>
                e is IllegalMoveException &&
                e.moveIndex == 4 &&
                e.moveNumber == 2 &&
                e.side == PlayerColor.black &&
                e.token == 'Qxe4',
          ),
        ),
      );
    });
  });
}
