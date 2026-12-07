import 'package:dartchess_webok/dartchess_webok.dart';

import '../models/chess_game.dart';
import '../models/game_metadata.dart';
import '../models/game_player.dart';
import '../models/game_result.dart';
import '../models/linked_account.dart';

class PgnParseOutcome {
  const PgnParseOutcome({required this.games, required this.errors});

  final List<ChessGame> games;
  final List<String> errors;
}

class PgnParserService {
  const PgnParserService();

  /// Parses one or more games from [rawPgn] using `dartchess`.
  /// Never throws on malformed games; collects per-game errors instead.
  PgnParseOutcome parseMultiGamePgn({
    required String rawPgn,
    required ChessPlatform platform,
    String? linkedUsername,
  }) {
    if (rawPgn.trim().isEmpty) {
      return const PgnParseOutcome(games: [], errors: []);
    }

    final parsedGames = <ChessGame>[];
    final errors = <String>[];

    try {
      final pgnGames = PgnGame.parseMultiGamePgn(rawPgn);
      for (var i = 0; i < pgnGames.length; i++) {
        try {
          final game = _normalizePgnGame(
            pgnGames[i],
            platform: platform,
            linkedUsername: linkedUsername,
          );
          parsedGames.add(game);
        } catch (e) {
          errors.add('Game #${i + 1}: $e');
        }
      }
    } catch (e) {
      errors.add('PGN document parse error: $e');
    }

    return PgnParseOutcome(games: parsedGames, errors: errors);
  }

  ChessGame _normalizePgnGame(
    PgnGame<PgnNodeData> pgnGame, {
    required ChessPlatform platform,
    String? linkedUsername,
  }) {
    final headers = pgnGame.headers;
    final whiteName = (headers['White'] ?? 'Unknown').trim();
    final blackName = (headers['Black'] ?? 'Unknown').trim();
    final whiteElo = int.tryParse(headers['WhiteElo'] ?? '');
    final blackElo = int.tryParse(headers['BlackElo'] ?? '');
    final result = GameResult.fromPgn(headers['Result']);
    final timeControl = headers['TimeControl'];
    final site = headers['Site'];
    final link = headers['Link'];
    final externalId = _extractExternalId(platform, link ?? site);
    final playedAtUtc = _parseUtcDateTime(headers);

    PlayerColor? playerColor;
    if (linkedUsername != null && linkedUsername.trim().isNotEmpty) {
      final target = linkedUsername.trim().toLowerCase();
      if (whiteName.toLowerCase() == target) {
        playerColor = PlayerColor.white;
      } else if (blackName.toLowerCase() == target) {
        playerColor = PlayerColor.black;
      }
    }

    final event = headers['Event'];
    final rated = event != null
        ? event.toLowerCase().contains('rated') &&
              !event.toLowerCase().contains('unrated')
        : null;

    final rawSinglePgn = pgnGame.makePgn();
    final id = ChessGame.buildDeterministicId(
      platform: platform,
      externalId: externalId,
      whiteUsername: whiteName,
      blackUsername: blackName,
      playedAtUtc: playedAtUtc,
      timeControl: timeControl,
      pgn: rawSinglePgn,
    );

    return ChessGame(
      id: id,
      platform: platform,
      externalId: externalId,
      white: GamePlayer(username: whiteName, rating: whiteElo),
      black: GamePlayer(username: blackName, rating: blackElo),
      result: result,
      playedAtUtc: playedAtUtc,
      timeControl: timeControl,
      timeControlCategory: TimeControlCategory.fromTimeControl(timeControl),
      rated: rated,
      opening: headers['Opening'],
      eco: headers['ECO'],
      playerColor: playerColor,
      pgn: rawSinglePgn,
      importedAtUtc: DateTime.now().toUtc(),
      metadata: GameMetadata(
        event: event,
        site: site,
        termination: headers['Termination'],
        sourceUrl:
            link ?? (site != null && site.startsWith('http') ? site : null),
      ),
    );
  }

  String? _extractExternalId(ChessPlatform platform, String? url) {
    if (url == null || !url.startsWith('http')) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.pathSegments.isEmpty) return null;
    return uri.pathSegments.lastWhere((s) => s.isNotEmpty, orElse: () => '');
  }

  DateTime? _parseUtcDateTime(Map<String, String> headers) {
    final dateStr = headers['UTCDate'] ?? headers['Date'];
    if (dateStr == null || dateStr.contains('?')) return null;
    final dateParts = dateStr.split('.');
    if (dateParts.length != 3) return null;

    final year = int.tryParse(dateParts[0]);
    final month = int.tryParse(dateParts[1]);
    final day = int.tryParse(dateParts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;

    final timeStr = headers['UTCTime'] ?? headers['Time'] ?? '00:00:00';
    final timeParts = timeStr.split(':');
    final hour = timeParts.isNotEmpty ? (int.tryParse(timeParts[0]) ?? 0) : 0;
    final minute = timeParts.length > 1 ? (int.tryParse(timeParts[1]) ?? 0) : 0;
    final second = timeParts.length > 2 ? (int.tryParse(timeParts[2]) ?? 0) : 0;
    if (hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59 ||
        second < 0 ||
        second > 59) {
      return null;
    }

    final dt = DateTime.utc(year, month, day, hour, minute, second);
    // Reject calendar rollovers such as 2026.02.31 -> 2026-03-03.
    if (dt.year != year || dt.month != month || dt.day != day) return null;
    return dt;
  }
}
