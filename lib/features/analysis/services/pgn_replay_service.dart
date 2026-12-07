import 'package:dartchess_webok/dartchess_webok.dart';

import '../../../data/models/chess_game.dart';
import '../../../data/models/game_result.dart';
import '../exceptions/engine_exceptions.dart';
import '../exceptions/pgn_replay_exceptions.dart';
import '../models/game_position.dart';
import '../models/game_position_sequence.dart';
import 'uci_protocol_driver.dart';

/// Internal bundle pairing a [GamePositionSequence] with live `dartchess` [Position]s
/// so downstream services can perform legal-move checks without re-parsing the PGN.
class PgnReplayTrace {
  const PgnReplayTrace({required this.sequence, required this.positions});

  final GamePositionSequence sequence;
  final List<Position> positions;
}

/// Validates and replays PGN games into deterministic sequences of legal [GamePosition]s.
///
/// Reuses `dartchess_webok` (`PgnGame`, `Setup.parseFen`, `Position`) for parsing
/// and legality checks while enforcing strict syntax, variant, FEN, and move errors.
class PgnReplayService {
  const PgnReplayService();

  static const Set<String> _supportedVariants = {
    'chess',
    'standard',
    'from position',
    'classical',
    'normal',
    '?',
  };

  static final RegExp _moveNumberPrefixRegex = RegExp(r'^\d+\.+');
  static final RegExp _moveNumberOnlyRegex = RegExp(r'^\d+\.+$');
  static final RegExp _nagRegex = RegExp(r'^\$\d{1,4}$|^[?!]{1,2}$');
  static final RegExp _nagSuffixRegex = RegExp(r'[?!]{1,2}$');
  static final RegExp _sanLikeTokenRegex = RegExp(
    r'^(?:(?:[KQRBN][a-h]?[1-8]?x?[a-h][1-8]|(?:[a-h]x)?[a-h][1-8](?:=?[QRBNqrbn])?|[pnbrqkPNBRQK]?@[a-h][1-8]|O-O-O|O-O|0-0-0|0-0)[+#]?|--|Z0|0000|@@@@)$',
  );

  /// Replays an imported [ChessGame] into an ordered [GamePositionSequence].
  GamePositionSequence replayGame(ChessGame game) {
    return replayGameWithTrace(game).sequence;
  }

  /// Replays a standalone PGN document into an ordered [GamePositionSequence].
  GamePositionSequence replayPgn(
    String rawPgn, {
    String gameId = 'standalone',
  }) {
    return replayPgnWithTrace(rawPgn, gameId: gameId).sequence;
  }

  /// Replays [game] and retains live `dartchess` [Position] instances for move checks.
  PgnReplayTrace replayGameWithTrace(ChessGame game) {
    return replayPgnWithTrace(game.pgn, gameId: game.id);
  }

  /// Replays [rawPgn] and retains live `dartchess` [Position] instances for [PgnPositionReconstructor].
  PgnReplayTrace replayPgnWithTrace(
    String rawPgn, {
    String gameId = 'standalone',
  }) {
    if (rawPgn.trim().isEmpty) {
      throw const MissingPgnException();
    }

    _validateMovetextSyntax(rawPgn);

    final List<PgnGame<PgnNodeData>> pgnGames;
    try {
      pgnGames = PgnGame.parseMultiGamePgn(rawPgn);
    } catch (e) {
      throw InvalidPgnException('Failed to parse game PGN: $e');
    }

    if (pgnGames.isEmpty) {
      throw const MissingPgnException('Game PGN contains no valid game data.');
    }

    final warnings = <String>[];
    if (pgnGames.length > 1) {
      warnings.add(
        'PGN contained ${pgnGames.length} games; replayed the first game only.',
      );
    }

    final pgnGame = pgnGames.first;
    final headers = Map<String, String>.unmodifiable(pgnGame.headers);

    _validateVariant(headers['Variant']);
    final startingPosition = _resolveStartingPosition(headers, warnings);
    final startingFen = startingPosition.fen;

    final mainlineNodes = _collectMainlineNodes(pgnGame.moves, warnings);
    if (mainlineNodes.isEmpty) {
      throw const MissingPgnException('Game contains no moves to replay.');
    }

    final initialSide = startingPosition.turn == Side.white
        ? PlayerColor.white
        : PlayerColor.black;

    final replayedPositions = <GamePosition>[
      GamePosition(
        positionIndex: 0,
        moveNumber: startingPosition.fullmoves,
        sideToMove: initialSide,
        fen: startingFen,
        isInitial: true,
        isFinal: false,
        isCheck: startingPosition.isCheck,
        comments: List<String>.unmodifiable(pgnGame.comments),
      ),
    ];
    final chessPositions = <Position>[startingPosition];

    var currentPosition = startingPosition;
    var hasCommentOrNag = pgnGame.comments.isNotEmpty;
    var hasVariations = false;

    for (var i = 0; i < mainlineNodes.length; i++) {
      final entry = mainlineNodes[i];
      final nodeData = entry.node.data;
      final plyIndex = i + 1;
      final moveNumber = currentPosition.fullmoves;
      final mover = currentPosition.turn == Side.white
          ? PlayerColor.white
          : PlayerColor.black;

      final move = currentPosition.parseSan(nodeData.san);
      if (move == null) {
        throw IllegalMoveException(
          san: nodeData.san,
          moveIndex: plyIndex,
          moveNumber: moveNumber,
          side: mover,
          fen: currentPosition.fen,
        );
      }

      final (nextPosition, normalizedSan) = currentPosition.makeSan(move);
      final isCapture =
          move is NormalMove &&
          (currentPosition.board.pieceAt(move.to) != null ||
              normalizedSan.contains('x'));
      final isPromotion = move is NormalMove && move.promotion != null;
      final isCheck = nextPosition.isCheck;
      final nextSide = nextPosition.turn == Side.white
          ? PlayerColor.white
          : PlayerColor.black;

      final nodeComments = <String>[
        ...?nodeData.startingComments,
        ...?nodeData.comments,
      ];
      final nodeNags = List<int>.unmodifiable(nodeData.nags ?? const <int>[]);
      if (nodeComments.isNotEmpty || nodeNags.isNotEmpty) {
        hasCommentOrNag = true;
      }
      if (entry.hasVariations) {
        hasVariations = true;
      }

      replayedPositions.add(
        GamePosition(
          positionIndex: plyIndex,
          moveNumber: moveNumber,
          sideToMove: nextSide,
          playedBy: mover,
          sanNotation: normalizedSan,
          uciNotation: move.uci,
          fen: nextPosition.fen,
          isInitial: false,
          isFinal: i == mainlineNodes.length - 1,
          isCapture: isCapture,
          isCheck: isCheck,
          isPromotion: isPromotion,
          comments: List<String>.unmodifiable(nodeComments),
          nags: nodeNags,
          hasVariations: entry.hasVariations,
        ),
      );
      chessPositions.add(nextPosition);
      currentPosition = nextPosition;
    }

    if (hasVariations) {
      warnings.add(
        'Side variations are present in the PGN; only the mainline was replayed.',
      );
    }
    if (hasCommentOrNag) {
      warnings.add(
        'PGN comments or NAG annotations were preserved as metadata and excluded from move replay.',
      );
    }

    final headerResult = headers['Result']?.trim();
    if (currentPosition.isCheckmate &&
        headerResult != null &&
        (headerResult == '1-0' || headerResult == '0-1')) {
      final expectedWinner = currentPosition.turn == Side.white ? '0-1' : '1-0';
      if (headerResult != expectedWinner) {
        warnings.add(
          'PGN Result header ($headerResult) does not match final checkmate ($expectedWinner).',
        );
      }
    }

    final sequence = GamePositionSequence(
      gameId: gameId,
      startingFen: startingFen,
      positions: List<GamePosition>.unmodifiable(replayedPositions),
      totalHalfMoves: mainlineNodes.length,
      validationStatus: warnings.isEmpty
          ? ReplayValidationStatus.valid
          : ReplayValidationStatus.validWithWarnings,
      warnings: List<String>.unmodifiable(warnings),
      headers: headers,
      isFinalCheckmate: currentPosition.isCheckmate,
      isFinalStalemate: currentPosition.isStalemate,
      isFinalInsufficientMaterial: currentPosition.isInsufficientMaterial,
    );

    return PgnReplayTrace(
      sequence: sequence,
      positions: List<Position>.unmodifiable(chessPositions),
    );
  }

  void _validateVariant(String? variantHeader) {
    if (variantHeader == null || variantHeader.trim().isEmpty) return;
    final normalized = variantHeader.trim().toLowerCase();
    if (!_supportedVariants.contains(normalized)) {
      throw UnsupportedVariantException(variantHeader.trim());
    }
  }

  Position _resolveStartingPosition(
    Map<String, String> headers,
    List<String> warnings,
  ) {
    final fenHeader = headers['FEN'];
    if (fenHeader == null) {
      return Position.initialPosition(Rule.chess);
    }
    if (fenHeader.trim().isEmpty) {
      throw const InvalidStartingFenException(
        'PGN [FEN] header is empty.',
        fen: '',
      );
    }

    final setupHeader = headers['SetUp']?.trim();
    if (setupHeader != null && setupHeader != '1') {
      warnings.add('PGN [FEN] header specified with SetUp "$setupHeader".');
    } else if (!headers.containsKey('SetUp')) {
      warnings.add('PGN provided [FEN] header without [SetUp "1"].');
    }

    try {
      final validated = UciProtocolDriver.validateFen(fenHeader);
      return Position.setupPosition(Rule.chess, Setup.parseFen(validated.fen));
    } on InvalidFenException catch (e) {
      throw InvalidStartingFenException(e.message, fen: fenHeader);
    } catch (e) {
      throw InvalidStartingFenException(
        'Invalid starting FEN in PGN: $e',
        fen: fenHeader,
      );
    }
  }

  List<_MainlineEntry> _collectMainlineNodes(
    PgnNode<PgnNodeData> root,
    List<String> warnings,
  ) {
    final result = <_MainlineEntry>[];
    var current = root;
    while (current.children.isNotEmpty) {
      final hasVariations = current.children.length > 1;
      final child = current.children.first;
      result.add(_MainlineEntry(node: child, hasVariations: hasVariations));
      current = child;
    }
    return result;
  }

  /// Validates PGN header/comment/variation balance and rejects unrecognized movetext tokens
  /// that `PgnGame.parseMultiGamePgn` would otherwise skip silently.
  void _validateMovetextSyntax(String rawPgn) {
    final stripped = StringBuffer();
    final lines = rawPgn.replaceAll('\r\n', '\n').split('\n');
    var inBraceComment = false;
    var variationDepth = 0;

    for (final line in lines) {
      final trimmedLeft = line.trimLeft();
      if (!inBraceComment && trimmedLeft.startsWith('%')) {
        stripped.write(' ');
        continue;
      }
      if (!inBraceComment && _isHeaderTagLine(line.trim())) {
        stripped.write(' ');
        continue;
      }

      var i = 0;
      while (i < line.length) {
        final ch = line[i];
        if (inBraceComment) {
          if (ch == '}') {
            inBraceComment = false;
            stripped.write(' ');
          }
          i++;
          continue;
        }
        if (ch == '{') {
          inBraceComment = true;
          stripped.write(' ');
          i++;
          continue;
        }
        if (ch == ';') {
          break;
        }
        if (ch == '(') {
          variationDepth++;
          stripped.write(' ');
          i++;
          continue;
        }
        if (ch == ')') {
          variationDepth--;
          if (variationDepth < 0) {
            throw const InvalidPgnException(
              'Unbalanced PGN variation closing parenthesis `)`.',
              token: ')',
            );
          }
          stripped.write(' ');
          i++;
          continue;
        }
        if (ch == '[' || ch == ']') {
          throw InvalidPgnException(
            'Malformed PGN header tag delimiter `$ch` in movetext.',
            token: ch,
          );
        }
        stripped.write(ch);
        i++;
      }
      stripped.write(' ');
    }

    if (inBraceComment) {
      throw const InvalidPgnException(
        'Unclosed PGN comment `{` without matching `}`.',
        token: '{',
      );
    }
    if (variationDepth != 0) {
      throw const InvalidPgnException(
        'Unclosed PGN variation `(` without matching `)`.',
        token: '(',
      );
    }

    final rawTokens = stripped.toString().split(RegExp(r'\s+'));
    for (final rawToken in rawTokens) {
      if (rawToken.isEmpty) continue;
      if (_isValidMovetextToken(rawToken)) continue;
      throw InvalidPgnException(
        'Unrecognized token "$rawToken" in PGN movetext.',
        token: rawToken,
      );
    }
  }

  bool _isHeaderTagLine(String trimmedLine) {
    if (!trimmedLine.startsWith('[') || !trimmedLine.endsWith(']')) {
      return false;
    }
    return RegExp(r'^\[[A-Za-z0-9_]+\s+"(?:[^"\\]|\\.)*"\]$')
        .hasMatch(trimmedLine);
  }

  bool _isValidMovetextToken(String token) {
    if (token == '1-0' ||
        token == '0-1' ||
        token == '1/2-1/2' ||
        token == '*') {
      return true;
    }
    if (_moveNumberOnlyRegex.hasMatch(token)) return true;
    if (_nagRegex.hasMatch(token)) return true;

    // Strip optional glued move-number prefix (e.g. `1.e4` or `1...Nf6`) and trailing `!?` NAGs.
    var candidate = token.replaceFirst(_moveNumberPrefixRegex, '');
    if (candidate.isEmpty) return true;
    candidate = candidate.replaceFirst(_nagSuffixRegex, '');
    if (candidate.isEmpty) return false;

    return _sanLikeTokenRegex.hasMatch(candidate);
  }
}

class _MainlineEntry {
  const _MainlineEntry({required this.node, required this.hasVariations});

  final PgnChildNode<PgnNodeData> node;
  final bool hasVariations;
}
