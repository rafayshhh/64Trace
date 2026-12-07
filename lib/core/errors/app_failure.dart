/// Typed failure hierarchy for clean error handling across API and storage layers.
sealed class AppFailure implements Exception {
  const AppFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure(super.message, {this.statusCode});
  final int? statusCode;
}

final class AccountNotFoundFailure extends AppFailure {
  const AccountNotFoundFailure(super.message);
}

final class RateLimitFailure extends AppFailure {
  const RateLimitFailure(super.message);
}

final class StorageFailure extends AppFailure {
  const StorageFailure(super.message);
}

final class EngineFailure extends AppFailure {
  const EngineFailure(super.message);
}

final class AnalysisFailure extends AppFailure {
  const AnalysisFailure(super.message);
}

final class AnalysisCancelledFailure extends AppFailure {
  const AnalysisCancelledFailure([super.message = 'Analysis cancelled.']);
}
