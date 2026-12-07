# 64Trace — API Integration

## Chess.com Public Data API (PubAPI)
- **Base URL**: `https://api.chess.com/pub`
- **Endpoints**:
  - `GET /player/{username}` — Public profile lookup.
  - `GET /player/{username}/stats` — Current ratings per category.
  - `GET /player/{username}/games/archives` — Monthly archive URLs.
  - `GET {archiveUrl}/pgn` — Monthly PGN archive retrieval.
- **Controlled Import**: Discovers archives and imports most-recent-first, with configurable limits and cancellation.

## Lichess Public API
- **Base URL**: `https://lichess.org/api`
- **Endpoints**:
  - `GET /user/{username}` — Public profile & `perfs` ratings.
  - `GET /games/user/{username}` — Public game export (PGN/NDJSON) with `max`, `since`, `until`, `pgnInJson`.
  - `GET /user/{username}/rating-history` — Public rating history.

## Rate Limits & CORS
- Both services map HTTP `404` -> `AccountNotFoundFailure`, `429` -> `RateLimitFailure`, and other errors -> `NetworkFailure`.
- On Flutter Web, browsers restrict `User-Agent` headers. If a browser blocks direct cross-origin requests, a minimal stateless CORS proxy (storing zero personal data) can be configured in `DioClientFactory`.
