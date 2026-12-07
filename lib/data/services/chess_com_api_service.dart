import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_failure.dart';
import '../../core/network/dio_client.dart';
import '../models/linked_account.dart';

/// Service for Chess.com Public Data API (PubAPI).
/// Respects rate limits and public-only access.
class ChessComApiService {
  ChessComApiService({Dio? dio})
    : _dio =
          dio ?? DioClientFactory.create(baseUrl: AppConstants.chessComBaseUrl);

  final Dio _dio;

  /// Validates and fetches public profile + current ratings for [username].
  Future<LinkedAccount> fetchPublicAccount(String username) async {
    final normalized = username.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw const AccountNotFoundFailure('Please enter a Chess.com username.');
    }

    try {
      final profileResp = await _dio.get<Map<String, dynamic>>(
        '/player/$normalized',
      );
      final profileData = profileResp.data ?? {};

      PlatformRatings ratings = const PlatformRatings();
      try {
        final statsResp = await _dio.get<Map<String, dynamic>>(
          '/player/$normalized/stats',
        );
        final statsData = statsResp.data ?? {};
        ratings = PlatformRatings(
          bullet: _extractRating(statsData['chess_bullet']),
          blitz: _extractRating(statsData['chess_blitz']),
          rapid: _extractRating(statsData['chess_rapid']),
        );
      } on DioException {
        // Stats endpoint is optional if player has no rated games yet.
      }

      return LinkedAccount(
        platform: ChessPlatform.chessCom,
        username: (profileData['username'] as String?) ?? normalized,
        connectedAt: DateTime.now().toUtc(),
        avatarUrl: profileData['avatar'] as String?,
        title: profileData['title'] as String?,
        ratings: ratings,
      );
    } on DioException catch (e) {
      throw _mapDioError(e, normalized);
    }
  }

  /// Discovers monthly game archive URLs (chronological order) for controlled importing.
  Future<List<String>> fetchArchiveUrls(
    String username, {
    CancelToken? cancelToken,
  }) async {
    final normalized = username.trim().toLowerCase();
    try {
      final resp = await _dio.get<Map<String, dynamic>>(
        '/player/$normalized/games/archives',
        cancelToken: cancelToken,
      );
      final archives = resp.data?['archives'] as List<dynamic>? ?? [];
      return archives.cast<String>();
    } on DioException catch (e) {
      throw _mapDioError(e, normalized);
    }
  }

  /// Retrieves raw PGN text for a specific monthly archive URL.
  Future<String> fetchMonthlyPgn(
    String archiveUrl, {
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await _dio.get<String>(
        '$archiveUrl/pgn',
        cancelToken: cancelToken,
        options: Options(responseType: ResponseType.plain),
      );
      return resp.data ?? '';
    } on DioException catch (e) {
      throw _mapDioError(e, archiveUrl);
    }
  }

  int? _extractRating(dynamic category) {
    if (category is Map<String, dynamic>) {
      final last = category['last'];
      if (last is Map<String, dynamic>) {
        return last['rating'] as int?;
      }
    }
    return null;
  }

  AppFailure _mapDioError(DioException e, String target) {
    final status = e.response?.statusCode;
    if (status == 404) {
      return AccountNotFoundFailure('Chess.com user "$target" was not found.');
    }
    if (status == 429) {
      return const RateLimitFailure(
        'Chess.com rate limit reached. Please wait a moment and try again.',
      );
    }
    return NetworkFailure(
      'Unable to reach Chess.com (${e.message ?? 'network error'}).',
      statusCode: status,
    );
  }
}
