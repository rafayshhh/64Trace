# 64Trace — Project Audit

**Date:** 2026-12-07  
**Branch:** `feature/game-import-foundation` (audited from `main` @ `c63c757`)

## 1. Current Architecture
64Trace uses a feature-based + repository architecture:
- `lib/app/`: `GoRouter` (`StatefulShellRoute.indexedStack`) and Material 3 dark-first theme (`AppTheme`, `AppColors`, `AppSpacing`, `AppRadii`).
- `lib/core/`: `AppConstants`, typed `AppFailure` hierarchy, `DioClientFactory`, `LocalStorageService` (Hive CE), and shared UI widgets (`ResponsiveShell`, `AppCard`, `EmptyStateView`, `StatusBadge`).
- `lib/data/`: `LinkedAccount` model, `ChessComApiService`, `LichessApiService`, and `AccountRepository`.
- `lib/features/`: `overview`, `activity`, `games`, `ratings`, `accounts`, `settings`.

## 2. Current Implementation Status
- **Working**: Responsive shell (bottom bar on mobile/narrow web, collapsible sidebar on desktop/wide web), 5 screens, Chess.com & Lichess public profile validation, local persistence of linked usernames, theme toggle.
- **Incomplete / Placeholder**: Game importing, PGN parsing, local game storage, functional `GamesScreen` filtering, real `ActivityScreen` contribution aggregation, and `SettingsScreen` export/import.

## 3. Problems Discovered & Technical Debt
1. **Outdated Starter Test**: `test/widget_test.dart` references `MyApp` and `package:material_ui/material_ui.dart` (which is not in `pubspec.yaml`), instead of `Trace64App`.
2. **Incomplete `LocalStorageService.clearAll()`**: Currently clears only `accountsBox`. As `games_box` and `import_meta_box` are added, `clearAll()` must clear all user-data boxes, and `SettingsScreen` needs a confirmation dialog before destructive clearing.
3. **Sample Data in Production**: `ActivityScreen` renders hardcoded `_sampleWeeks` data. While labeled as sample data, Milestone 2 must replace this with real `ContributionAggregator` output and a genuine empty state when no games exist.
4. **Missing `LICENSE` File**: No `LICENSE` file exists at the repository root. Recommended: **MIT** or **Apache-2.0** (to be added by the repository owner).
5. **Environment TLS Note**: In environments with a future system clock (`2026-12-07`), `dart pub` and `git push` may encounter TLS root/certificate validation errors against `pub.dev` or `github.com`.

## 4. Security & Privacy Considerations
- No passwords, OAuth, or platform credentials are collected.
- All personal chess data remains on-device in Hive CE.
- Browsers forbid setting custom `User-Agent` headers; `DioClientFactory` correctly guards `User-Agent` with `!kIsWeb`.

## 5. Proposed Implementation Sequence
1. Fix starter tests, `LocalStorageService.clearAll()`, and destructive action confirmation.
2. Integrate official 64Trace logo into assets, Android/Web icons, and UI.
3. Implement normalized `ChessGame` model and `dartchess`-backed `PgnParserService`.
4. Implement controlled Chess.com & Lichess game importing with progress, cancellation, and retry.
5. Implement `GameRepository` with deterministic deduplication in Hive CE.
6. Connect `GamesScreen`, `OverviewScreen`, and `ActivityScreen` (`ContributionAggregator`) to real imported games.
