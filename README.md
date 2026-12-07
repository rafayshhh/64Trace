<p align="center">
  <img src="assets/branding/64trace-logo.png" alt="64Trace Logo" width="120" />
</p>

# 64Trace

**Every game leaves a trace.**  
A free, open-source, local-first chess activity tracker and game analytics application by **KreateKode**.

---

## Core Principles
- **100% Free & Open Source** — No ads, no subscriptions.
- **Local-First** — No mandatory accounts, no app-owned cloud database. All personal chess data stays on your device.
- **Public APIs Only** — Connects to public Chess.com and Lichess usernames without OAuth, passwords, or platform credentials.
- **Platform Separation** — Chess.com and Lichess ratings are never combined into a single pool.

## Technology Stack
- **Flutter** (stable, Android & Web)
- **Riverpod** (`flutter_riverpod`) for state management
- **GoRouter** (`go_router`) for declarative navigation
- **Dio** (`dio`) for HTTP requests
- **Hive CE** (`hive_ce`, `hive_ce_flutter`) for local persistence (IndexedDB on Web, binary files on Android)
- **fl_chart** for rating progression charts
- **dartchess_webok** for cross-platform chess logic and PGN parsing
- **Stockfish 19** (`multistockfish` on Android, `stockfish-19-lite-single` WebAssembly Web Worker on Web) for local offline game analysis

## Architecture
```text
Public Chess APIs ──▶ Platform API Services (Dio) ──▶ Repositories ──▶ Local Storage (Hive CE)
                                                           │
                                                           ▼
                                              Riverpod Providers (State)
                                                           │
                                                           ▼
                                              Presentation Layer (UI)
```

## Key Features
- **Unified Overview & Player Explorer** — Track Chess.com and Lichess activity together (with ratings kept strictly separate) and explore any public Chess.com or Lichess player.
- **Stockfish 19 Game Analyzer** — Local offline full-game evaluation, move classifications, accuracy scores, and interactive PV exploration.
- **Training Center** — Spaced-repetition mistake library extracted from your analyzed games.
- **Player Analytics & Yearly Recap** — Contribution heatmaps, opening & time-control breakdowns, and shareable annual recap cards.
- **Themes & Customization** — 7 application themes with Light/Dark/System modes, 10 board themes, 7 piece styles, interface density, and reduced-motion preferences.
- **Guided Onboarding** — Welcoming first-launch setup for public Chess.com/Lichess profiles and appearance preferences, replayable anytime from Settings.

## Development Setup
1. Ensure Flutter (stable) is installed:
   ```bash
   flutter --version
   ```
2. Install dependencies:
   ```bash
   flutter pub get
   ```
3. Run static analysis and tests:
   ```bash
   flutter analyze
   flutter test
   ```
4. Run on Web or Android:
   ```bash
   flutter run -d chrome
   flutter run -d android
   ```

## Browser CORS Note
Both Chess.com (`api.chess.com/pub`) and Lichess (`lichess.org/api`) public endpoints are used directly. If a browser environment blocks specific cross-origin requests or custom `User-Agent` headers (browsers forbid setting `User-Agent` via XHR/Fetch), a minimal stateless CORS proxy (storing zero personal data) can be configured in `DioClientFactory` for Web builds.

## Milestone Status
- [x] Flutter project initialized for Android & Web
- [x] Dark-first Material 3 design system & tokens
- [x] Responsive navigation shell (Bottom bar on mobile, collapsible sidebar on desktop/web)
- [x] 5 main screens: Overview, Activity, Games, Ratings, Settings
- [x] Chess.com & Lichess public profile validation & local persistence
- [x] Full game importing, PGN parsing, Hive CE storage, JSON/PGN backup & Activity heatmap (Milestone 2)
- [x] Local Stockfish 19 Game Analyzer foundation for Android & Web Worker WASM (Milestone 3)
