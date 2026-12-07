# Changelog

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
