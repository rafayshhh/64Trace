# Changelog

## Milestone 2 — `feature/game-import-foundation` (2026-12-07)
### Added
- Engineering documentation (`docs/PROJECT_AUDIT.md`, `ARCHITECTURE.md`, `DATA_MODEL.md`, `API_INTEGRATION.md`, `LOCAL_STORAGE.md`, `BRANDING.md`, `TESTING.md`, `CONTRIBUTING.md`).
- Normalized `ChessGame` model, `PgnParserService` (`dartchess`), controlled Chess.com & Lichess importers, `GameRepository` with deduplication, `GamesScreen` search/filtering, and `ContributionAggregator`.
- Official 64Trace logo integration across Android/Web icons, sidebar, Overview, About, and `README.md`.

### Fixed
- Replaced outdated starter `test/widget_test.dart`.
- Expanded `LocalStorageService.clearAll()` to clear all user-data boxes with confirmation dialog.

## Milestone 1 — `c63c757` (2026-12-07)
- Initial Flutter project setup, Material 3 dark-first design system, responsive 5-tab shell, and Chess.com/Lichess public profile validation.
