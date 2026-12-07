# 64Trace — Testing Guide

## Test Structure
- `test/account_model_test.dart` — `LinkedAccount` serialization & deserialization.
- `test/chess_game_model_test.dart` — `ChessGame` normalization, deterministic IDs, and edge cases.
- `test/pgn_parser_service_test.dart` — Single/multi-game PGN, missing headers, malformed PGN, Unicode names.
- `test/game_repository_test.dart` — Saving, deduplication, corrupt record recovery, and clearing.
- `test/contribution_aggregator_test.dart` — Daily counts, year boundaries, leap years, UTC-to-local conversion.
- `test/backup_service_test.dart` — Backup schema & validation tests.
- `test/api_services_test.dart` — Mocked `Dio` HTTP adapter tests for Chess.com & Lichess API services (200, 404, 429).
- `test/widget_test.dart` — `Trace64App` startup, navigation, and empty states.
- `test/analysis/chess_engine_service_test.dart` — `ChessEngineService` contract, UCI command lifecycle, strict FEN validation, White/Black POV score & mate separation, live `EngineAnalysisProgress` streaming, timeouts, concurrent-search rejection, and `stop()`/`isready` cancellation fence recovery.
- `test/analysis/pgn_replay_service_test.dart` — `PgnReplayService` standard/long games, comments/variations/NAGs, custom FENs, capture/en passant/check/promotion flags, and typed replay failures.
- `test/analysis/uci_output_parser_test.dart` — UCI line parsing, MultiPV normalization, `UciProtocolDriver` lifecycle & error handling.
- `test/analysis/pgn_position_reconstructor_test.dart` — Sequential FEN/SAN/UCI reconstruction, custom FEN, incomplete PGNs, and invalid move errors.
- `test/analysis/evaluation_normalizer_test.dart` — White/Black independent POV centipawn loss, outcome shifts, and mate score anchoring.
- `test/analysis/move_classifier_test.dart` — Deterministic move classification across all tiers (`brilliant`..`forced`..`missedWin`).
- `test/analysis/accuracy_and_insights_test.dart` — Proprietary `AccuracyCalculator` edge cases, `GameInsightsService`, `CriticalMoment`, and evidence-grounded `MoveExplanationService`.
- `test/analysis/game_analysis_pipeline_test.dart` — End-to-end pipeline with mocked `ChessEngineService`, cancellation, pause/resume, and failure propagation.
- `test/analysis/game_analyzer_screen_test.dart` — Responsive desktop & mobile `GameAnalyzerScreen` UI, chessboard sync, evaluation graph tap, PV variation exploration, GoRouter `/analyzer/:gameId`, and engine state controls.
- `test/analysis/analysis_model_repository_test.dart` — `GameAnalysis` v2 serialization, deterministic `analysisId`, multi-config `AnalysisRepository` deduplication, and corrupt record recovery.
- `test/training/training_services_test.dart` — Grounded `TrainingPositionExtractor`, `MistakeLibraryService` filtering/sorting, `TrainingAnswerEvaluator` tolerance & live-engine fallback, `ReviewScheduler`, and `TrainingRepository` deduplication.
- `test/training/training_screens_test.dart` — `TrainingCenterScreen`, `MistakeLibraryScreen` -> `GameAnalyzerScreen` ply navigation, `TrainingSessionScreen` board interaction/pawn promotion/summary, and `TrainingProgressScreen` rendering.
- `test/analytics/player_analytics_service_test.dart` — W/L/D, win %, platform separation, color stats, time-control categories, opening normalization, rating intelligence, weakness detection, cache invalidation, and empty datasets.
- `test/analytics/player_analytics_screen_test.dart` — `PlayerAnalyticsScreen` empty state, desktop/mobile layouts, and platform filtering.
- `test/recap/yearly_recap_service_test.dart` — Year selection, UTC/local boundaries, leap year 2024, monthly aggregation, streaks, ratings, year comparison, and `YearlyRecapCache` invalidation.
- `test/recap/yearly_recap_screen_test.dart` — `YearlyRecapScreen` empty state, heatmap, Story Mode navigation, share-card preview, and desktop/mobile layouts.

## Commands
```bash
dart format .
flutter analyze
flutter test
```
