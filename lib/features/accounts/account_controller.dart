import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_failure.dart';
import '../../core/storage/local_storage_service.dart';
import '../../data/models/linked_account.dart';
import '../../data/repositories/account_repository.dart';
import '../../data/services/chess_com_api_service.dart';
import '../../data/services/lichess_api_service.dart';

final localStorageProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService();
});

/// Blocks new work while restore or clear is changing local storage.
final localDataMutationProvider = StateProvider<bool>((ref) => false);

/// Signals that backup restore or data clearing changed Hive outside controllers.
final localDataRevisionProvider = StateProvider<int>((ref) => 0);

final chessComApiProvider = Provider<ChessComApiService>((ref) {
  return ChessComApiService();
});

final lichessApiProvider = Provider<LichessApiService>((ref) {
  return LichessApiService();
});

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  return AccountRepository(
    storage: ref.watch(localStorageProvider),
    chessComApi: ref.watch(chessComApiProvider),
    lichessApi: ref.watch(lichessApiProvider),
  );
});

class AccountsState {
  const AccountsState({
    this.chessCom,
    this.lichess,
    this.isConnectingChessCom = false,
    this.isConnectingLichess = false,
    this.chessComError,
    this.lichessError,
  });

  final LinkedAccount? chessCom;
  final LinkedAccount? lichess;
  final bool isConnectingChessCom;
  final bool isConnectingLichess;
  final String? chessComError;
  final String? lichessError;

  bool get hasAnyConnected => chessCom != null || lichess != null;

  AccountsState copyWith({
    LinkedAccount? chessCom,
    LinkedAccount? lichess,
    bool clearChessCom = false,
    bool clearLichess = false,
    bool? isConnectingChessCom,
    bool? isConnectingLichess,
    String? chessComError,
    String? lichessError,
    bool clearChessComError = false,
    bool clearLichessError = false,
  }) {
    return AccountsState(
      chessCom: clearChessCom ? null : (chessCom ?? this.chessCom),
      lichess: clearLichess ? null : (lichess ?? this.lichess),
      isConnectingChessCom: isConnectingChessCom ?? this.isConnectingChessCom,
      isConnectingLichess: isConnectingLichess ?? this.isConnectingLichess,
      chessComError: clearChessComError
          ? null
          : (chessComError ?? this.chessComError),
      lichessError: clearLichessError
          ? null
          : (lichessError ?? this.lichessError),
    );
  }
}

class AccountsController extends StateNotifier<AccountsState> {
  AccountsController(this._repository)
    : super(
        AccountsState(
          chessCom: _repository.getSavedAccount(ChessPlatform.chessCom),
          lichess: _repository.getSavedAccount(ChessPlatform.lichess),
        ),
      );

  final AccountRepository _repository;

  Future<bool> connect(ChessPlatform platform, String username) async {
    state = switch (platform) {
      ChessPlatform.chessCom => state.copyWith(
        isConnectingChessCom: true,
        clearChessComError: true,
      ),
      ChessPlatform.lichess => state.copyWith(
        isConnectingLichess: true,
        clearLichessError: true,
      ),
    };

    try {
      final account = await _repository.connectAccount(platform, username);
      state = switch (platform) {
        ChessPlatform.chessCom => state.copyWith(
          chessCom: account,
          isConnectingChessCom: false,
        ),
        ChessPlatform.lichess => state.copyWith(
          lichess: account,
          isConnectingLichess: false,
        ),
      };
      return true;
    } on AppFailure catch (e) {
      state = switch (platform) {
        ChessPlatform.chessCom => state.copyWith(
          isConnectingChessCom: false,
          chessComError: e.message,
        ),
        ChessPlatform.lichess => state.copyWith(
          isConnectingLichess: false,
          lichessError: e.message,
        ),
      };
      return false;
    } catch (e) {
      state = switch (platform) {
        ChessPlatform.chessCom => state.copyWith(
          isConnectingChessCom: false,
          chessComError: 'Unexpected error: $e',
        ),
        ChessPlatform.lichess => state.copyWith(
          isConnectingLichess: false,
          lichessError: 'Unexpected error: $e',
        ),
      };
      return false;
    }
  }

  Future<void> disconnect(ChessPlatform platform) async {
    await _repository.disconnectAccount(platform);
    state = switch (platform) {
      ChessPlatform.chessCom => state.copyWith(
        clearChessCom: true,
        clearChessComError: true,
      ),
      ChessPlatform.lichess => state.copyWith(
        clearLichess: true,
        clearLichessError: true,
      ),
    };
  }

  Future<void> clearAllLocalData() async {
    await _repository.clearAll();
    state = const AccountsState();
  }
}

final accountsControllerProvider =
    StateNotifierProvider<AccountsController, AccountsState>((ref) {
      ref.watch(localDataRevisionProvider);
      return AccountsController(ref.watch(accountRepositoryProvider));
    });

final themeModeProvider = StateProvider<ThemeMode>((ref) {
  final storage = ref.watch(localStorageProvider);
  final saved = storage.settingsBox.get(AppConstants.themeModeKey);
  return switch (saved) {
    'light' => ThemeMode.light,
    _ => ThemeMode.dark,
  };
});
