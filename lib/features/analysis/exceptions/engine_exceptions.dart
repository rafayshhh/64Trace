import '../../../core/errors/app_failure.dart';

/// Base exception for local chess engine failures.
base class EngineException extends EngineFailure {
  const EngineException(super.message);
}

/// Thrown when the chess engine binary/WASM runtime is unavailable on the host platform.
final class EngineUnavailableException extends EngineException {
  const EngineUnavailableException([
    super.message = 'Chess engine is unavailable on this platform.',
  ]);
}

/// Thrown when the chess engine fails during startup or UCI handshake.
final class EngineInitializationException extends EngineException {
  const EngineInitializationException([
    super.message = 'Failed to initialize the chess engine.',
  ]);
}

/// Thrown when engine initialization, readiness check, or search exceeds its timeout.
final class EngineTimeoutException extends EngineException {
  const EngineTimeoutException([
    super.message = 'Chess engine operation timed out.',
  ]);
}

/// Thrown when an ongoing engine search is cancelled via stop or dispose.
final class EngineCancelledException extends EngineException {
  const EngineCancelledException([
    super.message = 'Chess engine search was cancelled.',
  ]);
}

/// Thrown when a caller supplies a syntactically or structurally invalid FEN.
final class InvalidFenException extends EngineException {
  const InvalidFenException(this.fen, [String? reason])
    : super(
        reason == null
            ? 'Invalid FEN string: $fen'
            : 'Invalid FEN string ($reason): $fen',
      );

  final String fen;
}

/// Thrown when a caller starts an evaluation while another search is already active.
final class ConcurrentAnalysisException extends EngineException {
  const ConcurrentAnalysisException([
    super.message =
        'Cannot start a new engine analysis while another search is active.',
  ]);
}
