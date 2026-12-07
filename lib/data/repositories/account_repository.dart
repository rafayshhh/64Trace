import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../models/linked_account.dart';
import '../services/chess_com_api_service.dart';
import '../services/lichess_api_service.dart';

class AccountRepository {
  AccountRepository({
    required LocalStorageService storage,
    required ChessComApiService chessComApi,
    required LichessApiService lichessApi,
  })  : _storage = storage,
        _chessComApi = chessComApi,
        _lichessApi = lichessApi;

  final LocalStorageService _storage;
  final ChessComApiService _chessComApi;
  final LichessApiService _lichessApi;

  String _keyFor(ChessPlatform platform) => switch (platform) {
        ChessPlatform.chessCom => AppConstants.chessComAccountKey,
        ChessPlatform.lichess => AppConstants.lichessAccountKey,
      };

  LinkedAccount? getSavedAccount(ChessPlatform platform) {
    final raw = _storage.accountsBox.get(_keyFor(platform));
    if (raw == null || raw.isEmpty) return null;
    try {
      return LinkedAccount.fromJsonString(raw);
    } catch (_) {
      return null;
    }
  }

  Future<LinkedAccount> connectAccount(
    ChessPlatform platform,
    String username,
  ) async {
    final account = switch (platform) {
      ChessPlatform.chessCom => await _chessComApi.fetchPublicAccount(username),
      ChessPlatform.lichess => await _lichessApi.fetchPublicAccount(username),
    };
    await _storage.accountsBox.put(_keyFor(platform), account.toJsonString());
    return account;
  }

  Future<void> disconnectAccount(ChessPlatform platform) async {
    await _storage.accountsBox.delete(_keyFor(platform));
  }

  Future<void> clearAll() async {
    await _storage.clearAll();
  }
}
