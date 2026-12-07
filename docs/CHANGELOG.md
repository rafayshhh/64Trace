# Changelog

## Milestone 3.9 — UI/UX, Theming, Customization & Onboarding Overhaul (`main`, 2026-12-08)
### Added
- **Centralized Theme Engine (`lib/app/theme/app_palette.dart`, `lib/features/themes/app_theme_controller.dart`):** Added `AppPalette` (`ThemeExtension`) with 7 curated themes (*64Trace Default*, *Midnight*, *Graphite*, *Forest*, *Ocean*, *Warm Sand*, *Classic*), Light/Dark/System appearance modes, `InterfaceDensity` (Comfortable/Compact), and `reducedMotion` persisted in Hive `settings_box`.
- **Themes & Customization Hub (`lib/features/themes/board_theme_screen.dart`):** Expanded `BoardThemePreset` to 10 board themes and `PieceThemePreset` to 7 piece styles with live interactive `ChessboardWidget` preview, board display toggles, and Reset to Defaults.
- **Onboarding Experience (`lib/features/onboarding/onboarding_screen.dart`):** Added `/onboarding` with welcome screen, 5-page feature tour, separate Chess.com/Lichess public username setup, theme personalization, and replay support from Settings.
- **Player Explorer (`lib/features/player_explorer/`):** Added `/explorer` to search public Chess.com and Lichess players separately and open their public games in the Game Analyzer.
- **Regression Tests:** Added `test/themes/app_theme_controller_test.dart` and `test/onboarding/onboarding_screen_test.dart` (93 tests passing).

## Milestone 3.8 — Master Engineering Audit & Stabilization (`feature/game-import-foundation`, 2026-12-08)
### Fixed
- **UCI Timeout Recovery Fence:** `UciProtocolDriver.evaluatePosition` now runs `stop` -> `bestmove` flush -> `isready`/`readyok` synchronization on search timeouts so delayed responses cannot leak into subsequent searches.
- **Cascading Game Deletion:** `GameRepository.deleteGame` now removes associated analyses, variants, checkpoints, training attempts, and review records cleanly without leaving orphans.
- **Complete Backup Export/Restore:** `BackupService` now exports and restores `importMetadata` and `settings` alongside accounts, games, analyses, and training records while preserving v1 backwards compatibility.
- **Training Ownership & Analytics Determinism:** `TrainingPositionExtractor` excludes games with null `playerColor` so opponent moves are never attributed to the user; `WeaknessDetectionService` uses deterministic FNV-1a IDs instead of `hashCode`; `PlayerAnalyticsService` excludes undated games from bounded date-range filters.
- **CI Workflow:** Updated `.github/workflows/ci.yml` with Flutter dependency caching, `flutter build apk --debug`, and `flutter build web --release`.

## Milestone 3.7 — Yearly Chess Recap (Phase 7) (`feature/game-import-foundation`, 2026-12-08)
### Added
- `YearlyRecapService`, `YearlyRecapCache`, and `RecapCardExportService` (`lib/features/recap/`) reusing `ContributionAggregator` and `PlayerAnalyticsService` for local-year recaps, year-over-year comparisons, and client-side PNG card exports.
- `YearlyRecapScreen` (`/recap`), `YearlyContributionHeatmap`, 9-step Guided Story Mode, and 6 privacy-safe **64Trace** shareable recap cards (`lib/features/recap/widgets/`), linked from `OverviewScreen`.
- Recap unit & widget tests (`test/recap/yearly_recap_service_test.dart`, `test/recap/yearly_recap_screen_test.dart`) and `docs/YEARLY_RECAP.md`.

## Milestone 3.6 — Player Analytics & Performance Intelligence (Phase 6) (`feature/game-import-foundation`, 2026-12-08)
### Added
- `PlayerAnalyticsService`, `RatingIntelligenceService`, `OpeningNormalizer`, and `WeaknessDetectionService` (`lib/features/analytics/services/`) computing local-first performance, playing habits, color/time-control/opening breakdowns, strictly separated Chess.com & Lichess rating intelligence, and rule-based weakness insights.
- Memoized `PlayerAnalyticsCache` and `playerAnalyticsReportProvider` (`lib/features/analytics/controllers/player_analytics_controller.dart`).
- Responsive `PlayerAnalyticsScreen` (`/analytics`) linked from `OverviewScreen` with `fl_chart` rating charts, filter controls, and clickable opening game drill-downs.
- Unit & widget test suites (`test/analytics/player_analytics_service_test.dart`, `test/analytics/player_analytics_screen_test.dart`) and `docs/PLAYER_ANALYTICS.md`.

## Milestone 3.5 — Review & Training Center (Phase 5) (`feature/game-import-foundation`, 2026-12-08)
### Added
- `TrainingPositionExtractor`, `MistakeLibraryService`, `ReviewScheduler`, and `TrainingAnswerEvaluator` (`lib/features/training/services/`) extracting verified positions from local `GameAnalysis` records, filtering/sorting mistakes, computing deterministic spaced-review schedules, and evaluating exact/MultiPV/live-engine candidate moves with tolerance.
- Dedicated **Training** navigation tab (`/training`, `/training/mistakes`, `/training/session`, `/training/progress`) in `ResponsiveShell` & `app_router.dart`, plus `?ply=N` deep-link support into `GameAnalyzerScreen`.
- `TrainingCenterScreen`, `MistakeLibraryScreen`, interactive `TrainingSessionScreen` (with side-to-move `ChessboardWidget` legal move input, pawn promotion picker, hidden answer before attempt, constructive feedback, and session summary), and `TrainingProgressScreen` (`fl_chart` activity chart & category accuracy).
- Hive CE `training_box` persistence (`TrainingRepository`) and `BackupService` export/restore compatibility without modifying imported PGNs.
- Phase 5 test suites (`test/training/training_services_test.dart`, `test/training/training_screens_test.dart`, expanded `test/backup_service_test.dart`) and updated documentation.

## Milestone 3.4 — Complete Game Analyzer Interface (Phase 4) (`feature/game-import-foundation`, 2026-12-07)
### Added
- Responsive desktop/web (`>= 960px` multi-panel) and mobile (`< 960px` tabbed board-first) `GameAnalyzerScreen` (`lib/features/analysis/screens/game_analyzer_screen.dart`).
- Read-only `ChessboardWidget` + custom vector Staunton `ChessPieceWidget` (`chess_piece_painter.dart`) with flip orientation, move/arrow overlays, check highlights, and `dartchess_webok` legal target dots.
- Synchronized `EvaluationBar`, interactive `fl_chart` `EvaluationGraph`, accessible `MoveClassificationBadge` (`!!`, `!`, `★`, `+`, `•`, `?!`, `?`, `??`, `✕`, `→`) + `MoveListPanel`, `MoveDetailsPanel` with PV `Explore Line` variation stepping, `GameSummaryHeader` with accuracy & critical moment chips, and `AnalyzerControlsBar`.
- Deep-linkable `/analyzer/:gameId` GoRouter route and contextual `View Analysis` / `Resume Analysis` / `Open Analyzer` entry points in `GameDetailScreen`.
- Comprehensive Phase 4 widget & navigation tests (`test/analysis/game_analyzer_screen_test.dart`).

## Milestone 3.3 — Move Classification Engine (Phase 3) (`feature/game-import-foundation`, 2026-12-07)
### Added
- `EvaluationComparisonService` (`evaluation_normalizer.dart`) for independent White/Black centipawn loss, signed deltas, forced-mate flags, and `OutcomeProspect` shifts.
- `MoveClassification.forced` (1-legal-move precedence before `brilliant`/blunder tiers), near-equal uncertainty protection, and tightened `missedWin` vs `blunder` separation in `MoveClassifier`.
- Enriched `MoveAnalysis` (with `gameId`, `positionIndex`, forced mate flags, outcome shift, PV, depth, explanation), `GameInsights`, and `CriticalMoment` models (`game_insights.dart`).
- `AccuracyCalculator` (documented logistic win-probability + exponential curve with explicit proprietary disclaimer), `GameInsightsService`, and rule-based `MoveExplanationService`.
- Deterministic `analysisId` (`GameAnalysis` schema v2), multi-config `AnalysisRepository` variant history without duplicates, and optional analysis export/restore in `BackupService`.
- Expanded tests (`accuracy_and_insights_test.dart`, `evaluation_normalizer_test.dart`, `move_classifier_test.dart`, `analysis_model_repository_test.dart`, `backup_service_test.dart`) and updated `docs/GAME_ANALYZER.md`.

## Milestone 3.2 — PGN-to-Position Pipeline (Phase 2) (`feature/game-import-foundation`, 2026-12-07)
### Added
- `PgnReplayService` (`lib/features/analysis/services/pgn_replay_service.dart`), typed `PgnReplayException` hierarchy (`pgn_replay_exceptions.dart`), `GamePosition`, and `GamePositionSequence` models for deterministic mainline replay with comments, NAGs, variations, custom starting FENs, and strict variant/token/legality validation.
- Indexed sequential pipeline `GameAnalysisPipeline.analyzePositionSequence` (`PositionAnalysisEntry`, `PositionSequenceAnalysisResult`) with FEN verification, optional `maxTotalDurationMs`, live depth/eval forwarding, ETA estimation, and `AnalysisCheckpoint` pause/resume support via `AnalysisRepository` and `AnalysisController`.
- `test/analysis/pgn_replay_service_test.dart` and expanded `test/analysis/game_analysis_pipeline_test.dart` (including `UciProtocolDriver` integration test), plus updated `docs/GAME_ANALYZER.md`.

## Milestone 3.1 — Stockfish Engine Foundation Hardening (`feature/game-import-foundation`, 2026-12-07)
### Added
- Expanded engine interface `ChessEngineService` (`typedef ChessEngine = ChessEngineService;`) with `isAvailable()`, `sendCommand()`, `newGame()`, `setPosition()`, `evaluatePosition()`, and `progressStream`.
- Dedicated typed engine exceptions in `lib/features/analysis/exceptions/engine_exceptions.dart` (`EngineException`, `EngineUnavailableException`, `EngineInitializationException`, `EngineTimeoutException`, `EngineCancelledException`, `InvalidFenException`, `ConcurrentAnalysisException`).
- `EngineEvaluation` and `EngineAnalysisProgress` (`EngineSearchStatus`) models keeping `centipawnScore` and `mateScore` strictly separate under White-positive normalization.
- `dartchess_webok` FEN validation in `UciProtocolDriver`, concurrent init/search guards, live `progressStream` emission, and post-`stop()` `isready`/`readyok` fence against stale `bestmove` leakage.
- Comprehensive engine unit suite (`test/analysis/chess_engine_service_test.dart`) and architecture/protocol documentation (`docs/GAME_ANALYZER.md`).

## Milestone 3 — Game Analyzer Foundation (`feature/game-import-foundation`, 2026-12-07)
### Added
- Cross-platform local Stockfish 19 engine abstraction (`ChessEngine`, `UciOutputParser`, `UciProtocolDriver`, conditional `engine_factory`):
  - Android: `multistockfish` (`^0.7.1`, `StockfishFlavor.light` with embedded ~1.1 MB NNUE).
  - Flutter Web: `stockfish-19-lite-single.js` + `.wasm` (`stockfish@19.0.1`) in a dedicated Web Worker via `package:web`.
- Analysis models (`GameAnalysis`, `MoveAnalysis`, `PositionEvaluation`, `EngineConfiguration`, `AnalysisProgress`, `MoveClassification`).
- `PgnPositionReconstructor` (`dartchess_webok`), `EvaluationNormalizer`, `MoveClassifier`, and `GameAnalysisPipeline`.
- Local persistence in Hive CE `analysis_box` via `AnalysisRepository` and Riverpod `AnalysisController`.
- Minimal analysis controls (depth, time/move, MultiPV, Analyze/Re-analyze, Cancel, progress, ACPL & move evaluation list) in `GameDetailScreen`.
- Comprehensive analysis unit & repository tests (`test/analysis/*`) and `docs/ANALYSIS_ARCHITECTURE.md`.

## Milestone 2 — `feature/game-import-foundation` (2026-12-07)
### Added
- Engineering documentation (`docs/FINAL_IMPLEMENTATION_AUDIT.md`, `docs/PROJECT_AUDIT.md`, `ARCHITECTURE.md`, `DATA_MODEL.md`, `API_INTEGRATION.md`, `LOCAL_STORAGE.md`, `BRANDING.md`, `TESTING.md`, `CONTRIBUTING.md`).
- Normalized `ChessGame` model with deterministic FNV-1a 64-bit fallback IDs, `ImportMetadata` model, `PgnParserService` (`dartchess`), controlled Chess.com & Lichess importers with scope selection, `GameRepository` with batch writes & deduplication, `GameDetailScreen`, `BackupService` (JSON export/restore), and `ContributionAggregator`.
- Official 64Trace logo integration across Android/Web icons, manifest/HTML metadata, sidebar, Overview, About, and `README.md`.

### Fixed
- Replaced outdated starter `test/widget_test.dart` and added `gamesListProvider` override for isolated widget testing.
- Fixed `_TotalGamesCard` `totalGames` constructor mismatch in `OverviewScreen` and wired real activity metrics & recent games.
- Replaced `pgn.hashCode` with `BigInt` FNV-1a 64-bit hashing in `ChessGame.buildDeterministicId` for cross-platform (Android & Web) stability.
- Added strict calendar date validation in `PgnParserService` to reject invalid dates like `2026.02.31`.
- Wired `GameRepository` batch writes (`putAll`), `ImportMetadata` sync persistence, `ImportGamesSheet` scope selection, `SettingsScreen` JSON/PGN export & Merge/Replace restore, and `web/index.html` branding.
- Expanded `LocalStorageService.clearAll()` to clear all user-data boxes with confirmation dialog.
- Removed hardcoded sample data from `ActivityScreen` and fake rating chart from `RatingsScreen`.

## Milestone 1 — `c63c757` (2026-12-07)
- Initial Flutter project setup, Material 3 dark-first design system, responsive 5-tab shell, and Chess.com/Lichess public profile validation.
