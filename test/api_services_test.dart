import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trace64/core/errors/app_failure.dart';
import 'package:trace64/data/models/linked_account.dart';
import 'package:trace64/data/services/chess_com_api_service.dart';
import 'package:trace64/data/services/lichess_api_service.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Object data, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  test(
    'Lichess stream decodes split UTF-8 and final line without newline',
    () async {
      final bytes = utf8.encode(
        '${jsonEncode({'pgn': 'é chess'})}\n\n${jsonEncode({'pgn': 'second'})}',
      );
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) {
          expect(options.queryParameters.containsKey('max'), isFalse);
          expect(options.queryParameters['pgnInJson'], isTrue);
          return ResponseBody(
            Stream.fromIterable(bytes.map((b) => Uint8List.fromList([b]))),
            200,
          );
        });
      expect(
        await LichessApiService(dio: dio).streamPublicGames('hero').toList(),
        ['é chess', 'second'],
      );
    },
  );
  test('Lichess stream rejects missing PGN and malformed JSON', () async {
    for (final payload in ['{"id":"x"}', '{broken']) {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter(
          (_) => ResponseBody.fromString(payload, 200),
        );
      await expectLater(
        LichessApiService(dio: dio).streamPublicGames('hero').toList(),
        throwsFormatException,
      );
    }
  });

  group('ChessComApiService', () {
    test('parses public profile and stats', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) {
          if (options.path == '/player/hikaru') {
            return _jsonBody({'username': 'Hikaru', 'title': 'GM'}, 200);
          }
          if (options.path == '/player/hikaru/stats') {
            return _jsonBody({
              'chess_blitz': {
                'last': {'rating': 3300},
              },
            }, 200);
          }
          return _jsonBody({}, 404);
        });

      final service = ChessComApiService(dio: dio);
      final account = await service.fetchPublicAccount('Hikaru');

      expect(account.platform, ChessPlatform.chessCom);
      expect(account.username, 'Hikaru');
      expect(account.title, 'GM');
      expect(account.ratings.blitz, 3300);
    });

    test(
      'maps 404 to AccountNotFoundFailure and 429 to RateLimitFailure',
      () async {
        final dio404 = Dio()
          ..httpClientAdapter = _MockAdapter((_) => _jsonBody({}, 404));
        expect(
          () => ChessComApiService(dio: dio404).fetchPublicAccount('missing'),
          throwsA(isA<AccountNotFoundFailure>()),
        );

        final dio429 = Dio()
          ..httpClientAdapter = _MockAdapter((_) => _jsonBody({}, 429));
        expect(
          () => ChessComApiService(dio: dio429).fetchPublicAccount('hikaru'),
          throwsA(isA<RateLimitFailure>()),
        );
      },
    );
  });

  group('LichessApiService', () {
    test('parses public profile and perfs ratings', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) {
          if (options.path == '/user/DrNykterstein') {
            return _jsonBody({
              'username': 'DrNykterstein',
              'title': 'GM',
              'perfs': {
                'bullet': {'rating': 3250},
                'blitz': {'rating': 3200},
                'classical': {'rating': 2850},
              },
            }, 200);
          }
          return _jsonBody({}, 404);
        });

      final service = LichessApiService(dio: dio);
      final account = await service.fetchPublicAccount('DrNykterstein');

      expect(account.platform, ChessPlatform.lichess);
      expect(account.ratings.bullet, 3250);
      expect(account.ratings.blitz, 3200);
      expect(account.ratings.classical, 2850);
    });
  });
}
