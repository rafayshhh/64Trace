# 64Trace — Local Storage

## Engine
64Trace uses **Hive CE** (`hive_ce` + `hive_ce_flutter`), which stores data in IndexedDB on Web and local binary files on Android.

## Boxes
- `accounts_box`: Linked Chess.com and Lichess `LinkedAccount` JSON strings.
- `settings_box`: User preferences (`theme_mode`).
- `games_box`: Normalized `ChessGame` JSON strings keyed by deterministic `ChessGame.id`.
- `import_meta_box`: Per-platform import metadata (last sync timestamp, last imported archive URL).
- `analysis_box`: Persisted `GameAnalysis` JSON strings keyed by `ChessGame.id` (schema versioned, separate from platform ratings).

## Data Integrity & Clearing
- Corrupt records are skipped safely during reads rather than crashing the app.
- `LocalStorageService.clearAll()` clears `accounts_box`, `games_box`, `import_meta_box`, and `analysis_box` after user confirmation.
