# 64Trace — Yearly Chess Recap (Phase 7)

## 1. Recap Calculations & Reuse
`YearlyRecapService` reuses `ContributionAggregator`, `PlayerAnalyticsService`, and `RatingIntelligenceService` over games falling within the selected local calendar year (`[year-01-01 .. year-12-31]`).

## 2. Date & Timezone Conventions
- `playedAtUtc` is converted via `toLocal()` (or explicit `timezoneOffset` in tests) before determining calendar year, month, and day.
- Leap years (e.g., 2024 with 366 days) and Dec 31 / Jan 1 boundaries are handled explicitly.
- Incomplete years (`year >= currentLocalYear`) are marked `In Progress`.

## 3. Highlights & Contribution Graph
- Highlights (longest analyzed game, best win streak, most active day, most played opening, favorite time control, favorite color, rating gain) are generated deterministically and omitted when sample thresholds are not met.
- `YearlyContributionHeatmap` renders 5 intensity levels (`0`, `1`, `2–3`, `4–6`, `7+` games) with tooltips and day tap drill-down.

## 4. Rating Snapshots & Year Comparisons
- `Chess.com` and `Lichess` rating journeys remain strictly separated.
- `YearComparisonReport` compares two years directly using available data without implying improvement from game volume alone.

## 5. Shareable Cards, Export & Privacy
- 6 branded **64Trace** cards render via `RepaintBoundary` and export locally to PNG (`RecapCardExportService`: Web download via `package:web`, local file save on Android/IO).
- No account IDs, emails, or private details are rendered, and no data is uploaded externally.
