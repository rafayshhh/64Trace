import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../data/models/chess_game.dart';
import '../../data/models/linked_account.dart';
import '../accounts/account_controller.dart';
import '../imports/import_controller.dart';

@immutable
class PlayerExplorerResult {
  const PlayerExplorerResult({
    required this.platform,
    required this.account,
    required this.recentGames,
  });

  final ChessPlatform platform;
  final LinkedAccount account;
  final List<ChessGame> recentGames;
}

@immutable
class PlayerExplorerState {
  const PlayerExplorerState({
    this.query = '',
    this.isSearching = false,
    this.chessComResult,
    this.lichessResult,
    this.chessComError,
    this.lichessError,
    this.searchHistory = const [],
  });

  final String query;
  final bool isSearching;
  final PlayerExplorerResult? chessComResult;
  final PlayerExplorerResult? lichessResult;
  final String? chessComError;
  final String? lichessError;
  final List<String> searchHistory;

  bool get hasSearched =>
      query.isNotEmpty &&
      (chessComResult != null ||
          lichessResult != null ||
          chessComError != null ||
          lichessError != null);
}

final playerExplorerControllerProvider =
    StateNotifierProvider<PlayerExplorerController, PlayerExplorerState>((ref) {
      return PlayerExplorerController(ref);
    });

class PlayerExplorerController extends StateNotifier<PlayerExplorerState> {
  PlayerExplorerController(this._ref) : super(const PlayerExplorerState());

  final Ref _ref;

  Future<void> searchUsername(String rawUsername) async {
    final username = rawUsername.trim();
    if (username.isEmpty) return;

    final updatedHistory = [
      username,
      ...state.searchHistory.where(
        (u) => u.toLowerCase() != username.toLowerCase(),
      ),
    ].take(8).toList();

    state = PlayerExplorerState(
      query: username,
      isSearching: true,
      searchHistory: updatedHistory,
    );

    final chessComApi = _ref.read(chessComApiProvider);
    final lichessApi = _ref.read(lichessApiProvider);
    final pgnParser = _ref.read(pgnParserProvider);

    PlayerExplorerResult? ccResult;
    String? ccError;
    try {
      final account = await chessComApi.fetchPublicAccount(username);
      final archives = await chessComApi.fetchArchiveUrls(account.username);
      final games = <ChessGame>[];
      if (archives.isNotEmpty) {
        final rawPgn = await chessComApi.fetchMonthlyPgn(archives.last);
        final parsed = pgnParser.parseMultiGamePgn(
          rawPgn: rawPgn,
          platform: ChessPlatform.chessCom,
          linkedUsername: account.username,
        );
        games.addAll(parsed.games);
      }
      ccResult = PlayerExplorerResult(
        platform: ChessPlatform.chessCom,
        account: account,
        recentGames: games.take(25).toList(),
      );
    } on AppFailure catch (e) {
      ccError = e.message;
    } catch (e) {
      ccError = 'Unable to reach Chess.com: $e';
    }

    PlayerExplorerResult? liResult;
    String? liError;
    try {
      final account = await lichessApi.fetchPublicAccount(username);
      final rawPgn = await lichessApi.exportPublicGames(
        account.username,
        max: 25,
      );
      final parsed = pgnParser.parseMultiGamePgn(
        rawPgn: rawPgn,
        platform: ChessPlatform.lichess,
        linkedUsername: account.username,
      );
      liResult = PlayerExplorerResult(
        platform: ChessPlatform.lichess,
        account: account,
        recentGames: parsed.games.take(25).toList(),
      );
    } on AppFailure catch (e) {
      liError = e.message;
    } catch (e) {
      liError = 'Unable to reach Lichess: $e';
    }

    if (!mounted) return;
    state = PlayerExplorerState(
      query: username,
      isSearching: false,
      chessComResult: ccResult,
      lichessResult: liResult,
      chessComError: ccError,
      lichessError: liError,
      searchHistory: updatedHistory,
    );
  }

  void clear() {
    state = PlayerExplorerState(searchHistory: state.searchHistory);
  }
}
