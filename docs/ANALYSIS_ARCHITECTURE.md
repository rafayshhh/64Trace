# 64Trace — Game Analyzer Architecture

## Overview
64Trace includes a local-first, offline-capable **Game Analyzer Foundation** powered by **Stockfish 19**. No remote analysis APIs, accounts, or PGN uploads are used.

```text
ChessGame (Hive CE `games_box`)
   │
   ▼
PgnPositionReconstructor (dartchess_webok)
   │  Sequential legal plies: FEN before/after, SAN, UCI, checkmate/stalemate/draw
   ▼
GameAnalysisPipeline
   ├──▶ ChessEngine (abstract UCI interface)
   │       ├── Android: AndroidStockfishEngine (multistockfish StockfishFlavor.light, ~1.1 MB NNUE)
   │       └── Web:     WebStockfishEngine (Web Worker + stockfish-19-lite-single.js/.wasm)
   ├──▶ EvaluationNormalizer (UCI side-to-move POV ─▶ White POV + capped CPL)
   └──▶ MoveClassifier (configurable centipawn/tactical classification)
   │
   ▼
GameAnalysis ──▶ AnalysisRepository (Hive CE `analysis_box`, keyed by ChessGame.id)
```

## Platform Engine Implementations
- **Android (`AndroidStockfishEngine`)**: Uses `multistockfish` (`^0.7.1`, `StockfishFlavor.light`), bundling Stockfish 19 with an embedded ~1.1 MB NNUE via FFI on native worker threads. Imported strictly under `dart.library.ffi` conditional imports.
- **Flutter Web (`WebStockfishEngine`)**: Runs `stockfish-19-lite-single.js` + `stockfish-19-lite-single.wasm` (`stockfish@19.0.1`, ~1.85 MB WASM + ~28 KB JS) inside a dedicated `Worker` via `package:web` (`dart:js_interop`). Single-threaded WASM requires no `COOP`/`COEP` HTTP headers and keeps the main Flutter UI thread responsive.
- **Licensing**: Stockfish, `multistockfish`, and `stockfish.js` are licensed under **GNU GPL v3.0** (`web/stockfish/Copying.txt`).

## Evaluation Normalization & ACPL Methodology
- UCI `score cp` and `score mate` are reported by Stockfish relative to the **side to move**. `UciOutputParser` and `EvaluationNormalizer` normalize every score to **White's perspective** (`whiteCp`, `whiteMateIn`, or `matedSide` for terminal checkmate).
- Mate scores are anchored at `±10,000 cp` minus a distance penalty (`min(mate, 99) * 10`) so closer mates rank strictly higher.
- Per-move **Centipawn Loss (CPL)** is `max(0, evalBefore_mover - evalAfter_mover)`, capped at `1,000 cp` so missed-mate transitions do not distort **Average Centipawn Loss (ACPL)** across the rest of the game.
- **No fabricated accuracy %**: 64Trace reports transparent **White/Black ACPL** and **Move Classification counts** instead of inventing an arbitrary accuracy percentage formula.

## Move Classification Rules & Limitations
`MoveClassifier` is decoupled from Stockfish and supports configurable `ClassificationThresholds`:
- `brilliant`: Near-best move (`<= 15 cp` loss), non-trivial material sacrifice (verified via post-reply material drop `>= 100 cp`), position not already trivially winning (`<= +300 cp`), and either top engine move or `>= 80 cp` MultiPV gap.
- `great`: Near-best move (`<= 15 cp` loss) that swings a losing position (`< -100 cp` to `>= 0`) or stands `>= 100 cp` ahead of the 2nd MultiPV line.
- `missedWin`: Dropped a decisive advantage (`>= +250 cp` or forced mate) by `>= 300 cp` or lost forced mate into non-winning territory.
- `best`, `excellent` (`<= 25 cp`), `good` (`<= 60 cp`), `inaccuracy` (`<= 120 cp`), `mistake` (`<= 250 cp`), `blunder` (`> 250 cp` or walked into forced mate).
- **Limitations**: Search strength is bounded by mobile/browser defaults (`depth: 12`, `movetimeMs: 1200`, `multiPv: 1`, `hashMb: 16`). Without `MultiPV >= 2`, `great` and `brilliant` gap checks fall back conservatively to turnaround/top-move criteria. Single-threaded Web WASM ignores `setoption name Threads`.

## Persistence & Controls
- Stored in Hive CE `analysis_box` (`GameAnalysis.currentSchemaVersion = 1`) keyed deterministically by `ChessGame.id`, completely isolated from `accounts_box` / platform ratings.
- Supports Depth (`8`, `12`, `15`), Time/move (`0.8s`, `1.2s`, `2.5s`), MultiPV (`1`, `2`, `3`), Start, Cancel (`stop()`), Progress reporting, and Re-analysis (overwriting by `gameId`).
