import 'dart:convert';

import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_failure.dart';
import '../../core/network/dio_client.dart';
import '../models/linked_account.dart';

/// Service for Lichess Public API.
/// Uses public endpoints only; no OAuth or credentials required.
class LichessApiService {
  LichessApiService({Dio? dio})
    : _dio =
          dio ?? DioClientFactory.create(baseUrl: AppConstants.lichessBaseUrl);

  final Dio _dio;

  /// Streams complete PGNs without buffering the player's entire archive.
  Stream<String> streamPublicGames(
    String username, {
    int? max,
    int? sinceMs,
    int? untilMs,
    CancelToken? cancelToken,
  }) async* {
    try {
      final response = await _dio.get<ResponseBody>(
        '/games/user/${Uri.encodeComponent(username.trim())}',
        queryParameters: {
          'max': ?max,
          'since': ?sinceMs,
          'until': ?untilMs,
          'pgnInJson': true,
          'opening': true,
        },
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: const Duration(minutes: 2),
          headers: {'Accept': 'application/x-ndjson'},
        ),
      );
      final body = response.data;
      if (body == null) throw const FormatException('Empty game response.');
      final lines = body.stream
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter());
      await for (final line in lines) {
        if (cancelToken?.isCancelled ?? false) return;
        if (line.trim().isEmpty) continue;
        final record = jsonDecode(line);
        if (record is! Map<String, dynamic> ||
            record['pgn'] is! String ||
            (record['pgn'] as String).trim().isEmpty) {
          throw const FormatException('Game response is missing PGN data.');
        }
        yield record['pgn'] as String;
      }
    } on DioException catch (e) {
      throw _mapDioError(e, username);
    }
  }

  /// Validates and fetches public profile + current ratings for [username].
  Future<LinkedAccount> fetchPublicAccount(String username) async {
    final normalized = username.trim();
    if (normalized.isEmpty) {
      throw const AccountNotFoundFailure('Please enter a Lichess username.');
    }

    try {
      final resp = await _dio.get<Map<String, dynamic>>('/user/$normalized');
      final data = resp.data ?? {};
      final perfs = data['perfs'] as Map<String, dynamic>? ?? {};

      final ratings = PlatformRatings(
        bullet: _extractPerfRating(perfs['bullet']),
        blitz: _extractPerfRating(perfs['blitz']),
        rapid: _extractPerfRating(perfs['rapid']),
        classical: _extractPerfRating(perfs['classical']),
      );

      return LinkedAccount(
        platform: ChessPlatform.lichess,
        username: (data['username'] as String?) ?? normalized,
        connectedAt: DateTime.now().toUtc(),
        title: data['title'] as String?,
        ratings: ratings,
      );
    } on DioException catch (e) {
      throw _mapDioError(e, normalized);
    }
  }

  /// Exports public games in PGN format for controlled local importing.
  Future<String> exportPublicGames(
    String username, {
    int max = 50,
    int? sinceMs,
    int? untilMs,
    CancelToken? cancelToken,
  }) async {
    final normalized = username.trim();
    try {
      final query = <String, dynamic>{
        'max': max,
        'opening': true,
        'pgnInJson': false,
      };
      if (sinceMs != null) query['since'] = sinceMs;
      if (untilMs != null) query['until'] = untilMs;

      final resp = await _dio.get<String>(
        '/games/user/$normalized',
        queryParameters: query,
        cancelToken: cancelToken,
        options: Options(
          headers: {'Accept': 'application/x-chess-pgn'},
          responseType: ResponseType.plain,
        ),
      );
      return resp.data ?? '';
    } on DioException catch (e) {
      throw _mapDioError(e, normalized);
    }
  }

  /// Fetches public rating history per time control.
  Future<List<dynamic>> fetchRatingHistory(String username) async {
    final normalized = username.trim();
    try {
      final resp = await _dio.get<List<dynamic>>(
        '/user/$normalized/rating-history',
      );
      return resp.data ?? [];
    } on DioException catch (e) {
      throw _mapDioError(e, normalized);
    }
  }

  int? _extractPerfRating(dynamic perf) {
    if (perf is Map<String, dynamic>) {
      return perf['rating'] as int?;
    }
    return null;
  }

  AppFailure _mapDioError(DioException e, String target) {
    final status = e.response?.statusCode;
    if (status == 404) {
      return AccountNotFoundFailure('Lichess user "$target" was not found.');
    }
    if (status == 429) {
      return const RateLimitFailure(
        'Lichess rate limit reached. Please wait a moment and try again.',
      );
    }
    return NetworkFailure(
      'Unable to reach Lichess (${e.message ?? 'network error'}).',
      statusCode: status,
    );
  }
}
