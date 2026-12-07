# 64Trace — Game Analyzer & Stockfish Engine Foundation

## 1. Engine Architecture

64Trace runs chess position evaluation strictly on-device behind a platform-agnostic `ChessEngineService` interface (`typedef ChessEngine = ChessEngineService;` for pipeline callers):

- **Interface:** [`lib/features/analysis/services/chess_engine.dart`](../lib/features/analysis/services/chess_engine.dart)
- **Shared UCI state machine:** [`lib/features/analysis/services/uci_protocol_driver.dart`](../lib/features/analysis/services/uci_protocol_driver.dart)
- **UCI parser:** [`lib/features/analysis/services/uci_output_parser.dart`](../lib/features/analysis/services/uci_output_parser.dart)
- **Typed exceptions:** [`lib/features/analysis/exceptions/engine_exceptions.dart`](../lib/features/analysis/exceptions/engine_exceptions.dart) (`EngineException`, `EngineUnavailableException`, `EngineInitializationException`, `EngineTimeoutException`, `EngineCancelledException`, `InvalidFenException`, `ConcurrentAnalysisException`)
- **Evaluation & progress models:**
  - [`EngineEvaluation`](../lib/features/analysis/models/engine_evaluation.dart) (`fen`, `centipawnScore`, `mateScore`, `sideToMove`, `depth`, `nodes`, `nodesPerSecond`, `principalVariation`, `bestMove`, `analyzedAtUtc`, `multiPvLines`)
  - [`EngineAnalysisProgress`](../lib/features/analysis/models/engine_analysis_progress.dart) (`currentDepth`, `currentEvaluation`, `currentPrincipalVariation`, `nodesSearched`, `completionStatus`)
- **Platform selection:** Conditional factory imports in [`engine_factory.dart`](../lib/features/analysis/services/engine_factory.dart) select `AndroidStockfishEngine` on `dart.library.ffi`, `WebStockfishEngine` on `dart.library.js_interop`, and `_UnsupportedChessEngine` otherwise.

```text
ChessEngineService
 ├── initialize() / isAvailable() / dispose()
 ├── sendCommand(String) / newGame() / setPosition(String fen)
 ├── evaluatePosition(fen, config) ──▶ EngineEvaluation
 ├── analyzePosition(fen, config)  ──▶ PositionEvaluation
 ├── stop()                        ──▶ stop + isready/readyok fence
 ├── statusStream                  ──▶ Stream<EngineStatus>
 └── progressStream                ──▶ Stream<EngineAnalysisProgress>
```

---

## 2. Android Engine Integration

- **Package:** [`multistockfish`](https://pub.dev/packages/multistockfish) `^0.7.1`
- **Implementation:** [`AndroidStockfishEngine`](../lib/features/analysis/services/android_stockfish_engine.dart)
- **Configuration:** Uses `StockfishFlavor.light` (Stockfish 19 with an embedded ~1.1 MB NNUE network) via native FFI worker threads so Flutter UI rendering never blocks.
- **Availability guard:** `isAvailable()` checks `Platform.isAndroid || Platform.isIOS`. Calling `initialize()` on unsupported targets throws `EngineUnavailableException`; overlapping initialization throws `ConcurrentAnalysisException`; native transport failures raise `EngineInitializationException`.
- **Android verification status:** Android APK debug compilation (`flutter build apk --debug`) and native packaging have been verified. Live Android device/emulator execution requires an attached Android target.

---

## 3. Web Engine Integration & Asset Management

- **Implementation:** [`WebStockfishEngine`](../lib/features/analysis/services/web_stockfish_engine.dart)
- **Worker & WASM assets:**
  - `web/stockfish/stockfish-19-lite-single.js`
  - `web/stockfish/stockfish-19-lite-single.wasm`
- **Why single-threaded WASM:** `stockfish-19-lite-single` runs inside a dedicated browser `Worker` via `package:web` (`dart:js_interop`) without requiring `Cross-Origin-Opener-Policy` (`COOP`) or `Cross-Origin-Embedder-Policy` (`COEP`) HTTP headers, ensuring compatibility with standard static hosting while keeping the Dart/UI main thread responsive.
- **Threads option handling:** `WebStockfishEngine` configures `UciProtocolDriver(supportsThreadsOption: false)` so `setoption name Threads` is not sent to the single-threaded Web Worker.

---

## 4. Licensing & Asset Provenance

- Stockfish 19, `multistockfish`, and `stockfish.js` (`stockfish@19.0.1` WASM assets in `web/stockfish/`) are licensed under the **GNU General Public License v3.0 (GPL-3.0)**.
- The verbatim GPL-3.0 license notice is preserved in [`web/stockfish/Copying.txt`](../web/stockfish/Copying.txt).

---

## 5. UCI Communication & Cancellation Protocol

1. **Initialization:** Sends `uci`, parses `id name` for engine metadata, waits for `uciok`, then sends `isready` and waits for `readyok` (default timeouts: 12s Android, 25s Web Worker). Concurrent `initialize()` calls throw `ConcurrentAnalysisException`.
2. **FEN validation:** Both `setPosition(fen)` and `evaluatePosition(fen, config)` validate syntax, rank count, active color, legal kings, and legality via `dartchess_webok` (`Setup.parseFen` + `Position.setupPosition`) before sending `position fen <fen>`. Invalid inputs raise `InvalidFenException` immediately.
3. **Options sync:** `Hash`, `Threads` (when supported), and `MultiPV` are updated on change and followed by `isready`/`readyok` before launching `go depth <d> [movetime <ms>]`.
4. **Live progress:** Every valid UCI `info` line updates MultiPV tracking (preferring deeper lines, and at equal depth preferring exact scores over `upperbound`/`lowerbound` bounds) and emits `EngineAnalysisProgress(completionStatus: EngineSearchStatus.searching)` on `progressStream`. Malformed or non-numeric `info` strings are ignored cleanly.
5. **Cancellation fence:** Calling `stop()` sets a cancellation flag, sends `stop`, waits briefly for any flushing `bestmove`, rejects the active search future with `EngineCancelledException`, and awaits `isready`/`readyok` before returning the engine to `EngineStatus.ready`. Delayed `bestmove` output from a cancelled search cannot leak into the next `evaluatePosition()` call.

---

## 6. Evaluation Perspective & Score Conventions

- **White-positive convention throughout the engine layer:**
  - Stockfish reports UCI `score cp` and `score mate` relative to the **side to move** in the searched FEN.
  - `UciOutputParser.toWhitePvLine` converts every score using `sign = (sideToMove == PlayerColor.white) ? 1 : -1`:
    - Positive `centipawnScore`: White advantage.
    - Negative `centipawnScore`: Black advantage.
    - Positive `mateScore` (`+N`): White has forced mate in `N` moves.
    - Negative `mateScore` (`-N`): Black has forced mate in `N` moves.
- **Strict separation of centipawns vs. mate distance:**
  - `EngineEvaluation` keeps `centipawnScore` and `mateScore` strictly separate and mutually exclusive (`centipawnScore == null` when `mateScore != null`, and `mateScore == null` when `centipawnScore != null`).
  - Numeric mate-to-centipawn anchoring (`±10000`) is applied only downstream in `EvaluationNormalizer` for centipawn-loss calculation, never inside `EngineEvaluation`.

---

## 7. PGN Replay Architecture & Position Generation (Phase 2)

- **Replay service:** [`PgnReplayService`](../lib/features/analysis/services/pgn_replay_service.dart) reuses `dartchess_webok` (`PgnGame.parseMultiGamePgn`, `Setup.parseFen`, `Position`) to transform any imported `ChessGame` or raw PGN into a deterministic [`GamePositionSequence`](../lib/features/analysis/models/game_position_sequence.dart).
- **Pre-replay validation:** Because `PgnGame.parseMultiGamePgn` skips unrecognized movetext tokens silently, `_validateMovetextSyntax` verifies balanced brace comments `{...}`, variation parentheses `(...)`, header tags, and SAN/NAG/result tokens beforehand. Malformed inputs throw [`MissingPgnException`](../lib/features/analysis/exceptions/pgn_replay_exceptions.dart) or [`InvalidPgnException`](../lib/features/analysis/exceptions/pgn_replay_exceptions.dart).
- **Position generation:** Each mainline game produces `N + 1` immutable [`GamePosition`](../lib/features/analysis/models/game_position.dart) snapshots indexed deterministically `0..N`:
  - `positionIndex == 0`: initial position (`isInitial: true`), carrying the starting FEN, active side to move, and starting move counter.
  - `positionIndex == 1..N`: resulting legal position after each half-move (`sanNotation`, `uciNotation`, `playedBy`, post-move `sideToMove`, `isCapture` including en passant, `isCheck`, `isPromotion`, `isFinal`, plus PGN `comments`, `nags`, and `hasVariations` flags).
- **FEN & variant handling:** Standard chess tags (`Chess`, `Standard`, `From Position`, `Classical`, `Normal`, `?`, or omitted `Variant`) are allowed; non-standard variants (e.g., `Crazyhouse`, `Chess960`, `Antichess`) raise `UnsupportedVariantException`. Custom `[FEN "..."]` starting setups are validated via `UciProtocolDriver.validateFen` and raise `InvalidStartingFenException` if illegal. Non-fatal notes (comments, NAGs, skipped variations, `[FEN]` without `[SetUp "1"]`) mark `ReplayValidationStatus.validWithWarnings` in `warnings`.
- **Move notation conventions:** PGN move text is parsed as SAN, normalized to canonical SAN (`position.makeSan`), and paired with 4/5-character UCI move strings (`e2e4`, `d7d8q`). Illegal or ambiguous moves abort replay immediately with `IllegalMoveException` identifying `moveIndex`, `moveNumber`, `side`, `token`, and prior `fen`.
- **Indexed evaluation association:** [`GameAnalysisPipeline.analyzePositionSequence`](../lib/features/analysis/services/game_analysis_pipeline.dart) sends each non-terminal FEN (from initial `0` onward) sequentially to `ChessEngineService.evaluatePosition`, verifies `evaluation.fen == position.fen`, stores every `PositionAnalysisEntry` in `entriesByIndex[position.positionIndex]`, and assembles ordered results by `0..N`. Forced mate scores (`mateScore`) stay strictly separate from `centipawnScore`, and every score follows White-positive convention (`+` favors White, `-` favors Black).
- **Progress, ETA, Pause/Resume & Cancellation:** [`AnalysisProgress`](../lib/features/analysis/models/analysis_progress.dart) exposes `totalPositions`, `completedPositions`, `currentMoveNumber`, `currentDepth` (streamed live from `engine.progressStream`), `currentEvaluation`, `percentageCompleted`, `estimatedRemainingTime`, and `AnalysisStatus.paused`. Pausing via `AnalysisController.pauseAnalysis()` stops the engine and persists an [`AnalysisCheckpoint`](../lib/features/analysis/models/position_analysis_result.dart) under `checkpoint:<gameId>` in Hive `analysis_box`; `resumeAnalysis(game)` skips already-evaluated positions whose FEN and `EngineConfiguration` match. Cancelling via `cancelAnalysis()` stops Stockfish, clears checkpoints, and never reports partial results as complete. Optional `maxTotalDurationMs` bounds total wall-clock analysis duration (`EngineTimeoutException`).

---

## 8. Move Classification, Accuracy, Insights & Persistence (Phase 3)

### Evaluation Comparison & Centipawn Loss Formula
- [`EvaluationComparisonService`](../lib/features/analysis/services/evaluation_normalizer.dart) computes mover-perspective scores from White-positive `PositionEvaluation`s (`sign = +1` for White, `-1` for Black) without subtracting raw mismatched numbers blindly.
- Ordinary centipawn evaluations clamp to `[-9000, 9000]` and per-move CPL is capped at `1,000 cp` (`max(0, anchoredBefore_mover - anchoredAfter_mover)`) so ACPL stays numerically stable across mate transitions.
- Forced mate flags (`forcedMateAvailable`, `forcedMateMissed`, `forcedMateAllowedToOpponent`) and outcome shifts (`winning >= +150 cp`, `equalOrBalanced [-150, +150] cp`, `losing <= -150 cp`) are tracked explicitly alongside scalar anchored scores.

### Forced Mate Handling & Classification Thresholds
[`MoveClassifier`](../lib/features/analysis/services/move_classifier.dart) classifies every move in strict precedence order using configurable `ClassificationThresholds`:
1. **`unknown`**: Missing evaluation evidence before or after the move (never fabricates certainty).
2. **`forced`**: Strictly 1 legal move existed in `positionBefore` (`legalMoves.size == 1`); never labeled `brilliant` or penalized as a mistake.
3. **Forced mate blunders & missed wins**: Allowing forced mate against (`mateAfter < 0` from non-mated position) -> `blunder`; losing forced mate or a decisive `>= 250 cp` advantage (`>= 300 cp` drop below `+150 cp` without falling below `-150 cp`) -> `missedWin` (or `blunder` if dropping below `-150 cp`).
4. **`brilliant`**: Non-forced material sacrifice (`materialAfterReply <= materialBefore - 100 cp`), `cpLoss <= 15`, not already trivially won (`beforeScore <= 300`), non-negative resulting score (`afterScore >= 0`), and either matches `bestMoveUci` or leads line #2 by `>= 80 cp`. Never assigned purely from an evaluation swing.
5. **`great`**: Non-forced near-best move (`cpLoss <= 15`) with `MultiPV gap >= 100 cp` or a critical defensive turnaround (`beforeScore < -100` to `afterScore >= 0`).
6. **`best`**: Matches `bestMoveUci` or `0 cp` loss.
7. **`excellent` (`<= 25 cp`) / `good` (`<= 60 cp`) / `inaccuracy` (`<= 120 cp`) / `mistake` (`<= 250 cp`) / `blunder` (`> 250 cp`)**, with conservative `excellent` classification for tiny fluctuations inside the near-equal `[-50, +50] cp` band.

### Accuracy Calculation (Proprietary Estimate)
[`AccuracyCalculator`](../lib/features/analysis/services/accuracy_calculator.dart) computes White and Black accuracy independently:
- Maps mover score \(s\) to win probability \(W(s) = \frac{1}{1 + 10^{-s / 400}}\) (clamped `[-1500, 1500]`; forced mate for mover = `1.0`, forced mate against = `0.0`).
- Per-move win-probability loss \(\Delta W = \max(0, W_{\text{before}} - W_{\text{after}})\).
- Move accuracy \(a = \text{clamp}\big(103.1668 \cdot e^{-3.5 \cdot \Delta W} - 3.1668,\; 0.0,\; 100.0\big)\), averaged per side (`null` when 0 evaluable moves exist).
- **Disclosure:** `GameAnalysis.accuracyDisclaimer` states explicitly that accuracy is a local proprietary 64Trace estimate, not an official Chess.com CAPS or Lichess accuracy rating, and does not measure overall chess skill.

### Critical Moments, Explanations & Persistence
- [`GameInsightsService`](../lib/features/analysis/services/game_insights_service.dart) computes tier totals (including `forcedMoves`), largest White-POV evaluation swing, ranked chronological `CriticalMoment`s, and outcome-shifting `majorTurningPoints`.
- [`MoveExplanationService`](../lib/features/analysis/services/move_explanation_service.dart) generates neutral, strictly rule-based explanations grounded in CPL, mate flags, and FEN-verified material drops (never inventing tactical claims like unverified forks or hanging pieces).
- [`AnalysisRepository`](../lib/features/analysis/repositories/analysis_repository.dart) persists `GameAnalysis` (`schemaVersion = 2`) with deterministic FNV-1a `analysisId`, supporting latest lookup by `gameId` and deduplicated multi-config history under `variant:<gameId>:<analysisId>`. [`BackupService`](../lib/data/services/backup_service.dart) preserves `analysisBox` entries on export/restore without altering original imported PGNs.

---

## 9. Known Limitations & Edge Cases

- Side variations (`(...)`) in PGN files are validated and flagged on the parent `GamePosition`, while evaluation covers only the primary mainline sequence (`children.first`).
- Without `MultiPV >= 2`, `great` uniqueness checks rely strictly on critical turnaround criteria and `brilliant` relies on verified sacrifices matching `bestMoveUci`.
- Single-threaded Web WASM (`stockfish-19-lite-single`) executes with 1 thread and skips UCI `Threads` configuration.
- Local mobile/browser analysis depth is bounded by default settings (`depth: 12`, `movetimeMs: 1200`, `hashMb: 16`) so multi-ply game sweeps complete within a practical battery/CPU budget.
- Desktop OS (`Windows`, `macOS`, `Linux`) returns `_UnsupportedChessEngine` (`isAvailable() == false`); supported engine execution targets are **Android** and **Flutter Web**.
- On headless Windows environments running behind an injected corporate/IDE HTTP proxy without loopback bypass, run `flutter test` with `NO_PROXY=127.0.0.1,localhost`.

---

## 10. Game Analyzer Interface (Phase 4)

- **Navigation & Deep Linking:** [`app_router.dart`](../lib/app/routing/app_router.dart) defines `/analyzer/:gameId` (`AppRoutes.analyzerFor`), resolving games either from router extras or `GameRepository`. [`GameDetailScreen`](../lib/features/games/game_detail_screen.dart) surfaces contextual entry buttons (`View Analysis`, `Resume Analysis` + `Restart`, or `Analyze Game` / `Open Analyzer`).
- **Responsive Dual Layout:** [`GameAnalyzerScreen`](../lib/features/analysis/screens/game_analyzer_screen.dart) provides a desktop/web multi-panel split (`>= 960px`: vertical eval bar + chessboard + nav bar on the left, interactive move list + move details on the right, evaluation graph below) and a mobile-first vertical layout (`< 960px`: pinned board/eval bar/nav controls at top with `Moves` / `Details` / `Graph` segmented panels below).
- **Board & Variation Exploration:** [`ChessboardWidget`](../lib/features/analysis/widgets/chessboard_widget.dart) + [`ChessPieceWidget`](../lib/features/analysis/widgets/chess_piece_painter.dart) render crisp vector Staunton pieces, last-move and best-move arrow overlays, and read-only `dartchess_webok` legal target dots. [`AnalyzerSessionController`](../lib/features/analysis/controllers/analyzer_session_controller.dart) manages synchronized board navigation, keyboard shortcuts (`ArrowLeft`, `ArrowRight`, `Home`, `End`, `F`, `Esc`), and read-only engine principal variation stepping (`Explore Line` / `Return to Game`) without modifying imported PGNs.
- **Evaluation Bar, Graph & Accessibility:** [`EvaluationBar`](../lib/features/analysis/widgets/evaluation_bar.dart) displays White-positive centipawn and separate mate scores without claiming win percentages; [`EvaluationGraph`](../lib/features/analysis/widgets/evaluation_graph.dart) (`fl_chart`) highlights mate zones, blunders/mistakes/inaccuracies/missed wins/brilliant moves, supports tap/click ply navigation, and updates alongside [`MoveListPanel`](../lib/features/analysis/widgets/move_list_panel.dart) using dual color + symbol glyphs (`MoveClassificationBadge`).

---

## 11. Review & Training Center (Phase 5)

- **Strictly Grounded Extraction:** [`TrainingPositionExtractor`](../lib/features/training/services/training_position_extractor.dart) joins saved `ChessGame` and `GameAnalysis` records, validates every candidate position's FEN, active turn, and engine `bestMoveUci` via `dartchess_webok`, focuses on the user's moves when `game.playerColor` is known, and surfaces recurring improvement categories (`missedCheckmates`, `unconvertedWins`, `tacticalOversights`, `openingErrors`, `endgameErrors`, `repeatedEvalDrops`) only when supported by at least 2 verified positions.
- **Mistake Library & Analyzer Jump:** [`MistakeLibraryScreen`](../lib/features/training/screens/mistake_library_screen.dart) filters by classification, game result, opening, time period, and search query, sorts by date/severity/game, and deep-links to `/analyzer/:gameId?ply=N` so `GameAnalyzerScreen` opens at the exact pre-mistake position.
- **Interactive Board Training & Alternative Tolerance:** [`ChessboardWidget`](../lib/features/analysis/widgets/chessboard_widget.dart) supports side-to-move legal move entry and pawn promotion selection when `allowSideToMoveInteraction` is enabled inside [`TrainingSessionScreen`](../lib/features/training/screens/training_session_screen.dart). [`TrainingAnswerEvaluator`](../lib/features/training/services/training_answer_evaluator.dart) keeps engine answers hidden before an attempt, evaluates exact best moves (`correct`), MultiPV candidates within tolerance (`<= 15 cp` strict / `<= 35 cp` `acceptableAlternative` without mate loss), and optionally checks uncached legal moves against local `ChessEngineService`.
- **Deterministic Spaced Review & Persistence:** [`ReviewScheduler`](../lib/features/training/services/review_scheduler.dart) prioritizes overdue/repeatedly missed positions (`incorrect` -> 4h re-review, `correct` -> `1d -> 3d -> interval * ease` up to `90d`, `acceptableAlternative` -> `1.2x` interval growth) and supports `ignoreSchedule` ("Practice Now"). [`TrainingRepository`](../lib/features/training/repositories/training_repository.dart) persists sessions, attempts, review schedules, and preferences in Hive box `training_box` (`BackupService` compatible) without mutating imported PGNs.

---

## 12. Commands for Running Tests

```powershell
$env:NO_PROXY = "127.0.0.1,localhost"
$env:no_proxy = "127.0.0.1,localhost"

dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test test/analysis/chess_engine_service_test.dart
flutter test test/analysis/pgn_replay_service_test.dart
flutter test test/analysis/accuracy_and_insights_test.dart
flutter test test/analysis/game_analysis_pipeline_test.dart
flutter test test/analysis/game_analyzer_screen_test.dart
flutter test test/training/training_services_test.dart
flutter test test/training/training_screens_test.dart
flutter test
flutter build apk --debug
flutter build web
```
