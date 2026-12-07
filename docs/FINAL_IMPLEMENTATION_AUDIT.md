# 64Trace — Final Implementation Audit

**Date:** 2026-12-07  
**Branch:** `feature/game-import-foundation` (starting SHA: `0e5d897`)

## 1. Existing Architecture & Features
- **Stack**: Flutter 3.50.0, Dart 3.14.0, Riverpod, GoRouter, Dio, Hive CE, `fl_chart`, `dartchess`.
- **Working**: Responsive 5-tab shell, dark-first Material 3 theme, official `64trace-logo.png` branding, Chess.com & Lichess public profile validation, PGN parsing via `dartchess`, controlled game importing, Hive CE local storage, `GamesScreen` filtering, and `ContributionAggregator`.

## 2. Issues Discovered
1. **Overview Build Mismatch**: `OverviewScreen` passes `totalGames: games.length` to `_TotalGamesCard`, but `_TotalGamesCard` constructor does not accept `totalGames` yet.
2. **Overview Placeholders**: `OverviewScreen` still has placeholder sections for Chess Activity and Recent Games instead of showing real `ContributionAggregator` stats and latest imported games.
3. **RatingsScreen Fake Chart**: `RatingsScreen` displays hardcoded `FlSpot(0, 1200)...` placeholder data. Must be replaced with real Lichess rating-history data or a truthful empty state.
4. **Game ID Stability**: `ChessGame.buildDeterministicId()` uses Dart's `String.hashCode` for fallback fingerprints, which is not guaranteed stable across Dart VM/Web runs. Must be replaced with a deterministic FNV-1a 64-bit hash (pure Dart, zero new dependencies).
5. **Import Completeness & Sync Metadata**: `import_meta_box` is not yet used to track last sync timestamps or archive cursors.
6. **Android & Web Starter Branding**: `android/app/src/main/AndroidManifest.xml`, `web/index.html`, and `web/manifest.json` still contain Flutter starter branding (`trace64`, `A new Flutter project.`).
7. **Settings Export/Import**: Export Local Data and Import Local Backup are still "coming soon" placeholders.
8. **Light Theme**: Light theme is incomplete and several widgets use hardcoded `AppColors.bgElevated` / `AppColors.borderSubtle`. We should either make light theme coherent or keep the app dark-only with clear UI wording.

## 3. Implementation Sequence
1. Fix `_TotalGamesCard` + `docs/FINAL_IMPLEMENTATION_AUDIT.md`.
2. Replace `hashCode` in `ChessGame.buildDeterministicId()` with deterministic FNV-1a 64-bit hash + batch writes in `GameRepository`.
3. Add `ImportMetadata` model & incremental sync in `ImportController` (supporting recent, last year, full archive).
4. Complete `OverviewScreen` (real stats, compact heatmap, recent games), `ActivityScreen` (dynamic year list), `GamesScreen` + `GameDetailScreen` (view/copy PGN, delete with confirmation), and `RatingsScreen` (real Lichess rating history or truthful empty state).
5. Implement JSON & PGN backup export + validated backup restoration in `SettingsScreen`.
6. Update Android & Web branding metadata.
7. Run `dart format`, `flutter analyze`, `flutter test`, `flutter build apk --debug`, `flutter build web`, and push to `origin/feature/game-import-foundation`.
