import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';

import '../../core/constants/app_constants.dart';
import '../../core/storage/local_storage_service.dart';
import '../accounts/account_controller.dart';
import 'board_theme.dart';

const String _boardCustomizationKey = 'board_customization';

final boardCustomizationProvider =
    StateNotifierProvider<BoardCustomizationController, BoardCustomization>((
      ref,
    ) {
      ref.watch(localDataRevisionProvider);
      return BoardCustomizationController(ref.watch(localStorageProvider));
    });

class BoardCustomizationController extends StateNotifier<BoardCustomization> {
  BoardCustomizationController(this._storage) : super(_load(_storage));

  final LocalStorageService _storage;

  static BoardCustomization _load(LocalStorageService storage) {
    if (!Hive.isBoxOpen(AppConstants.settingsBox)) {
      return const BoardCustomization();
    }
    final raw = storage.settingsBox.get(_boardCustomizationKey);
    if (raw == null || raw.isEmpty) return const BoardCustomization();
    try {
      return BoardCustomization.fromJsonString(raw);
    } catch (_) {
      return const BoardCustomization();
    }
  }

  Future<void> update(BoardCustomization next) async {
    state = next;
    if (Hive.isBoxOpen(AppConstants.settingsBox)) {
      await _storage.settingsBox.put(
        _boardCustomizationKey,
        next.toJsonString(),
      );
    }
  }
}
