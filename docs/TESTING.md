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
- `test/analysis/uci_output_parser_test.dart` — UCI line parsing, MultiPV normalization, `UciProtocolDriver` lifecycle & error handling.
- `test/analysis/pgn_position_reconstructor_test.dart` — Sequential FEN/SAN/UCI reconstruction, custom FEN, incomplete PGNs, and invalid move errors.
- `test/analysis/evaluation_normalizer_test.dart` — White/Black POV centipawn loss and mate score anchoring.
- `test/analysis/move_classifier_test.dart` — Deterministic move classification across all tiers (`brilliant`..`missedWin`).
- `test/analysis/game_analysis_pipeline_test.dart` — End-to-end pipeline with mocked `ChessEngine`, cancellation, and failure propagation.
- `test/analysis/analysis_model_repository_test.dart` — `GameAnalysis` serialization, Hive CE persistence, overwrite, and corrupt record recovery.

## Commands
```bash
dart format .
flutter analyze
flutter test
```
