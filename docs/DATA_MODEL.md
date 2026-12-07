# 64Trace — Data Model

## `LinkedAccount`
Stores a single linked public profile per platform (`ChessPlatform.chessCom` or `ChessPlatform.lichess`), including `username`, `connectedAt` (UTC), optional `avatarUrl`, `title`, and `PlatformRatings` (`bullet`, `blitz`, `rapid`, `classical`).

## `ChessGame`
Normalized representation of a game from either Chess.com or Lichess:
- `id`: Deterministic local ID (used as Hive key).
- `platform`: `ChessPlatform` (`chessCom` or `lichess`).
- `externalId`: Platform game ID or URL when available.
- `white` / `black`: `GamePlayer` (`username`, nullable `rating`).
- `result`: `GameResult` (`whiteWin`, `blackWin`, `draw`, `unknown`).
- `playedAtUtc`: `DateTime?` (stored in UTC; converted to local time for daily activity aggregation).
- `timeControl`: `String?` (raw PGN TimeControl, e.g. `180+2`) and `TimeControlCategory` (`bullet`, `blitz`, `rapid`, `classical`, `correspondence`, `unknown`).
- `rated`: `bool?`
- `opening`: `String?` and `eco`: `String?`
- `playerColor`: `PlayerColor?` (`white`, `black`, or `null` if unknown).
- `pgn`: `String` (original PGN preserved).
- `importedAtUtc`: `DateTime`
- `metadata`: `GameMetadata` (event, site, termination, sourceUrl).

## Deduplication Strategy
1. If `externalId` (or `metadata.sourceUrl`) is present, `id = "${platform.name}:$externalId"`.
2. Otherwise, a deterministic fingerprint is computed from `platform`, `white.username`, `black.username`, `playedAtUtc`, `timeControl`, and `pgn` length/prefix.
3. Refreshing an archive never creates duplicate entries.
