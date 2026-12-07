import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../constants/app_constants.dart';

abstract final class DioClientFactory {
  static Dio create({required String baseUrl}) {
    final headers = <String, dynamic>{
      'Accept': 'application/json',
    };

    // Browsers forbid setting custom User-Agent headers via XHR/Fetch.
    if (!kIsWeb) {
      headers['User-Agent'] = AppConstants.userAgent;
    }

    return Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 15),
        headers: headers,
      ),
    );
  }
}
