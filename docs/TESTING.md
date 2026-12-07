# 64Trace — Testing Guide

## Test Structure
- `test/account_model_test.dart` — `LinkedAccount` serialization & deserialization.
- `test/chess_game_model_test.dart` — `ChessGame` normalization, deterministic IDs, and edge cases.
- `test/pgn_parser_service_test.dart` — Single/multi-game PGN, missing headers, malformed PGN, Unicode names.
- `test/game_repository_test.dart` — Saving, deduplication, corrupt record recovery, and clearing.
- `test/contribution_aggregator_test.dart` — Daily counts, year boundaries, leap years, UTC-to-local conversion.
- `test/widget_test.dart` — `Trace64App` startup, navigation, empty states, and settings.

## Commands
```bash
dart format .
flutter analyze
flutter test
```
