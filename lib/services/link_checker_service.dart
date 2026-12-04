import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';

import '../models/link_record.dart';

/// Thrown when an internet-dependent link check is attempted offline.
class NoInternetConnectionException implements Exception {
  const NoInternetConnectionException([
    this.message =
        'No internet connection detected. Existing link statuses were preserved.',
  ]);

  final String message;

  @override
  String toString() => message;
}

typedef ConnectivityCheckFn = Future<bool> Function();

/// Result of inspecting a single download URL without downloading full binaries.
class LinkCheckOutcome {
  const LinkCheckOutcome({
    required this.status,
    this.httpStatusCode,
    this.finalUrl,
    this.errorMessage,
    required this.checkedAt,
  });

  final LinkStatus status;
  final int? httpStatusCode;
  final String? finalUrl;
  final String? errorMessage;
  final DateTime checkedAt;
}

/// Concurrent HTTP link verifier for Primary and Mirror download URLs.
class LinkCheckerService {
  LinkCheckerService({
    Dio? dio,
    ConnectivityCheckFn? connectivityCheck,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                followRedirects: true,
                maxRedirects: 5,
                validateStatus: (_) => true,
                headers: const {
                  'User-Agent': 'AbidDesk-LinkChecker/1.0 (abidstore.site)',
                  'Accept': '*/*',
                },
              ),
            ),
        _connectivityCheck = connectivityCheck ?? _defaultConnectivityCheck;

  final Dio _dio;
  final ConnectivityCheckFn _connectivityCheck;

  static Future<bool> _defaultConnectivityCheck() async {
    try {
      final result = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 3));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      // Fallback check against abidstore.site / cloudflare DNS in case example.com is blocked
      try {
        final fallback = await InternetAddress.lookup('1.1.1.1')
            .timeout(const Duration(seconds: 2));
        if (fallback.isNotEmpty) return true;
      } catch (_) {}
      try {
        final socket = await Socket.connect(
          '1.1.1.1',
          443,
          timeout: const Duration(seconds: 2),
        );
        socket.destroy();
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  Future<bool> hasInternetConnection() => _connectivityCheck();

  /// Checks a single URL using HEAD first, falling back to a minimal ranged GET
  /// (and cancelling the response stream immediately after headers arrive).
  Future<LinkCheckOutcome> checkSingleUrl(
    String url, {
    required int timeoutSeconds,
    bool verifyConnectivity = true,
  }) async {
    if (verifyConnectivity && !await hasInternetConnection()) {
      throw const NoInternetConnectionException();
    }

    final timeout = Duration(seconds: timeoutSeconds);
    final options = Options(
      sendTimeout: timeout,
      receiveTimeout: timeout,
      followRedirects: true,
      maxRedirects: 5,
      validateStatus: (_) => true,
    );

    try {
      Response<dynamic> response = await _dio
          .head<dynamic>(url, options: options)
          .timeout(timeout);

      var code = response.statusCode;

      // Retry with safe ranged GET if HEAD is unsupported or rejected by host.
      if (code == null ||
          code == 405 ||
          code == 501 ||
          code == 400 ||
          code == 403 ||
          code == 404) {
        final getOutcome = await _safeRangedGet(url, timeout: timeout);
        if (getOutcome != null) {
          response = getOutcome;
          code = response.statusCode;
        }
      }

      return _classifyResponse(url, response, code);
    } on DioException catch (e) {
      return _classifyDioException(e);
    } on TimeoutException {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        errorMessage: 'Request timed out after ${timeoutSeconds}s.',
        checkedAt: DateTime.now().toUtc(),
      );
    } on SocketException catch (e) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        errorMessage: 'Network/DNS error: ${e.message}',
        checkedAt: DateTime.now().toUtc(),
      );
    } catch (e) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        errorMessage: 'Request error: $e',
        checkedAt: DateTime.now().toUtc(),
      );
    }
  }

  Future<Response<dynamic>?> _safeRangedGet(
    String url, {
    required Duration timeout,
  }) async {
    final cancelToken = CancelToken();
    try {
      final response = await _dio
          .get<ResponseBody>(
            url,
            cancelToken: cancelToken,
            options: Options(
              responseType: ResponseType.stream,
              sendTimeout: timeout,
              receiveTimeout: timeout,
              followRedirects: true,
              maxRedirects: 5,
              validateStatus: (_) => true,
              headers: const {
                'Range': 'bytes=0-0',
              },
            ),
          )
          .timeout(timeout);

      // Cancel stream immediately so APK payloads are never downloaded.
      final body = response.data;
      if (body != null) {
        unawaited(
          body.stream.listen((_) {}, onError: (_) {}).cancel(),
        );
      }
      return response;
    } on DioException catch (e) {
      if (e.response != null) return e.response;
      rethrow;
    }
  }

  LinkCheckOutcome _classifyResponse(
    String originalUrl,
    Response<dynamic> response,
    int? statusCode,
  ) {
    final now = DateTime.now().toUtc();
    final realUriStr = response.realUri.toString();
    final finalUrl =
        realUriStr.isNotEmpty && realUriStr != originalUrl ? realUriStr : null;

    if (statusCode == null) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        finalUrl: finalUrl,
        errorMessage: 'No HTTP status code returned.',
        checkedAt: now,
      );
    }

    if (statusCode >= 200 && statusCode < 300) {
      return LinkCheckOutcome(
        status: LinkStatus.alive,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        checkedAt: now,
      );
    }

    if (statusCode == 404) {
      return LinkCheckOutcome(
        status: LinkStatus.broken,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        errorMessage: 'HTTP 404 — File or endpoint not found.',
        checkedAt: now,
      );
    }

    if (statusCode == 410) {
      return LinkCheckOutcome(
        status: LinkStatus.broken,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        errorMessage: 'HTTP 410 — Resource expired or permanently removed.',
        checkedAt: now,
      );
    }

    if (statusCode == 403 || statusCode == 401 || statusCode == 429) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        errorMessage:
            'HTTP $statusCode — Host restricted automated access; link may still work in browser.',
        checkedAt: now,
      );
    }

    if (statusCode >= 500 && statusCode < 600) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        errorMessage: 'HTTP $statusCode — Remote server error.',
        checkedAt: now,
      );
    }

    if (statusCode >= 300 && statusCode < 400) {
      return LinkCheckOutcome(
        status: LinkStatus.restrictedOrUnknown,
        httpStatusCode: statusCode,
        finalUrl: finalUrl,
        errorMessage: 'HTTP $statusCode — Redirect limit reached or unresolved.',
        checkedAt: now,
      );
    }

    return LinkCheckOutcome(
      status: LinkStatus.restrictedOrUnknown,
      httpStatusCode: statusCode,
      finalUrl: finalUrl,
      errorMessage: 'HTTP $statusCode — Unexpected response.',
      checkedAt: now,
    );
  }

  LinkCheckOutcome _classifyDioException(DioException e) {
    final now = DateTime.now().toUtc();
    if (e.response != null) {
      return _classifyResponse(
        e.requestOptions.uri.toString(),
        e.response!,
        e.response!.statusCode,
      );
    }

    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return LinkCheckOutcome(
          status: LinkStatus.restrictedOrUnknown,
          errorMessage: 'Connection timed out.',
          checkedAt: now,
        );
      case DioExceptionType.connectionError:
        return LinkCheckOutcome(
          status: LinkStatus.restrictedOrUnknown,
          errorMessage: 'DNS lookup or connection failed.',
          checkedAt: now,
        );
      case DioExceptionType.badCertificate:
        return LinkCheckOutcome(
          status: LinkStatus.restrictedOrUnknown,
          errorMessage: 'SSL/TLS certificate verification failed.',
          checkedAt: now,
        );
      case DioExceptionType.cancel:
        return LinkCheckOutcome(
          status: LinkStatus.restrictedOrUnknown,
          errorMessage: 'Request cancelled.',
          checkedAt: now,
        );
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        final err = e.error;
        if (err is SocketException) {
          return LinkCheckOutcome(
            status: LinkStatus.restrictedOrUnknown,
            errorMessage: 'Network/DNS failure: ${err.message}',
            checkedAt: now,
          );
        }
        return LinkCheckOutcome(
          status: LinkStatus.restrictedOrUnknown,
          errorMessage: e.message ?? 'Unknown network error.',
          checkedAt: now,
        );
    }
  }

  /// Checks all [records] concurrently bounded by [concurrencyLimit].
  Future<List<LinkRecord>> checkBatch(
    List<LinkRecord> records, {
    required int concurrencyLimit,
    required int timeoutSeconds,
    void Function(int completed, int total, LinkRecord updated)? onProgress,
  }) async {
    if (records.isEmpty) return const [];

    if (!await hasInternetConnection()) {
      throw const NoInternetConnectionException();
    }

    final workerCount =
        concurrencyLimit.clamp(1, records.length);
    final results = List<LinkRecord?>.filled(records.length, null);
    var nextIndex = 0;
    var completed = 0;

    Future<void> worker() async {
      while (true) {
        final idx = nextIndex++;
        if (idx >= records.length) break;
        final record = records[idx];
        final outcome = await checkSingleUrl(
          record.url,
          timeoutSeconds: timeoutSeconds,
          verifyConnectivity: false,
        );
        final updated = LinkRecord(
          id: record.id,
          appId: record.appId,
          urlType: record.urlType,
          url: record.url,
          status: outcome.status,
          httpStatusCode: outcome.httpStatusCode,
          finalUrl: outcome.finalUrl,
          lastCheckedAt: outcome.checkedAt,
          errorMessage: outcome.errorMessage,
        );
        results[idx] = updated;
        completed++;
        onProgress?.call(completed, records.length, updated);
      }
    }

    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.whereType<LinkRecord>().toList();
  }
}
