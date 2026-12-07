# 64Trace — Player Analytics & Performance Intelligence (Phase 6)

## 1. Data Sources & Platform Separation
- **Local-only:** Computed strictly from locally persisted Hive records (`ChessGame`, `LinkedAccount`, and `GameAnalysis`). No backend or external analytics calls are made.
- **Rating separation:** `Chess.com` and `Lichess` rating histories (`RatingIntelligenceService`) are always computed and plotted separately. Account snapshots (`LinkedAccount.ratings`) are clearly distinguished from chronological game-by-game ratings (`ChessGame.white.rating` / `black.rating`).
- **Platform switcher:** Users can inspect `Both Platforms (Combined)`, `Chess.com Only`, or `Lichess Only`, with an explicit active source indicator displayed at the top of `PlayerAnalyticsScreen`.

## 2. Statistical Definitions
- **Win / Loss / Draw Rates:** Computed over decided games (`wins + losses + draws`, excluding `GameResult.unknown` or missing `playerColor`).
- **Average Games / Week:** `datedGames.length / max(1, (newest - oldest).inDays + 1) * 7`.
- **Rating Volatility:** Population standard deviation of consecutive game-to-game rating deltas within the selected period (requires `>= 3` rating points).
- **Time-Control Categories:** Derived strictly from `ChessGame.timeControlCategory` (`bullet`, `blitz`, `rapid`, `classical`, `correspondence`, `unknown`); never guessed from wall-clock duration.
- **Color Stats:** Derived strictly from `ChessGame.playerColor`.

## 3. Opening Normalization
`OpeningNormalizer` trims whitespace, collapses repeated spaces, and strips trailing inline PGN move sequences while preserving distinct variation names (e.g., `Sicilian Defense: Najdorf` vs `Sicilian Defense: Dragon` remain separate).

## 4. Weakness Detection & Sample-Size Rules
- Categories or openings with `< 5` games are marked `Low sample`.
- `WeaknessDetectionService` surfaces rule-based insights only when supported by `>= 3` occurrences (e.g., repeated blunders, missed tactical wins, endgame precision drops in `<= 6`-piece or `<= 1200 cp` non-king/pawn positions, low-win-rate openings with `>= 5` games, or `>= 15%` win-rate gaps across time controls).

## 5. Memoized Caching
`PlayerAnalyticsCache` caches `PlayerAnalyticsReport` by `(filter.hashCode, gamesCount, latestGameTimestamp, analysisSignature, linkedAccounts)` and invalidates automatically when `gamesListProvider`, `analysisControllerProvider`, `accountsControllerProvider`, or `analyticsFilterProvider` changes.
