# 64Trace — Architecture

## Overview
64Trace is a **local-first** Flutter application targeting **Android** and **Flutter Web**. It has no app-owned backend or cloud database.

```text
Public Chess APIs (Chess.com / Lichess)
        │
        ▼
Platform API Services (Dio)
        │
        ▼
PGN Parser Service (dartchess) & Normalization
        │
        ▼
Repositories (AccountRepository, GameRepository)
        │
        ▼
Local Storage (Hive CE: IndexedDB on Web, binary files on Android)
        │
        ▼
Riverpod State & Controllers
        │
        ▼
Presentation Layer (ResponsiveShell + 5 Feature Screens)
```

## Folder Organization
- `lib/app/routing/` — `GoRouter` configuration with `StatefulShellRoute.indexedStack`.
- `lib/app/theme/` — Design tokens (`AppColors`, `AppSpacing`, `AppRadii`, `AppBreakpoints`) and `AppTheme`.
- `lib/core/` — Constants, typed `AppFailure`s, `DioClientFactory`, `LocalStorageService`, and reusable widgets.
- `lib/data/models/` — Domain/data models (`LinkedAccount`, `ChessGame`, `GamePlayer`, `GameResult`, `GameMetadata`).
- `lib/data/services/` — `ChessComApiService`, `LichessApiService`, `PgnParserService`, `ContributionAggregator`.
- `lib/data/repositories/` — `AccountRepository`, `GameRepository`.
- `lib/features/` — `overview`, `activity`, `games`, `ratings`, `accounts`, `imports`, `analysis`, `settings`.
- See [ANALYSIS_ARCHITECTURE.md](ANALYSIS_ARCHITECTURE.md) for local Stockfish engine integration (Android `multistockfish` + Web WASM Web Worker) and PGN analysis pipeline details.

## Platform Considerations
- **Web**: Hive CE uses IndexedDB. Custom `User-Agent` headers are omitted on Web (`!kIsWeb`).
- **Android**: Hive CE stores boxes in the app's local documents directory.
