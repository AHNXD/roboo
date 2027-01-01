import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A canned HTTP response for [FakeHttpAdapter].
class FakeReply {
  const FakeReply(this.statusCode, this.body, {this.headers = const {}});

  final int statusCode;

  /// Extra response headers (e.g. `retry-after`).
  final Map<String, String> headers;

  /// A `Map`/`List` is sent as JSON; a `String` is sent as-is (e.g. an HTML
  /// error page).
  final Object body;
}

/// Serves canned replies by request path, and records every request, so the
/// real `ApiServices` + interceptors run against it without a network.
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(this.routes);

  final Map<String, FakeReply> routes;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final reply = routes[options.path];
    if (reply == null) {
      throw StateError('No fake reply for ${options.path}');
    }
    final isJson = reply.body is! String;
    return ResponseBody.fromString(
      isJson ? jsonEncode(reply.body) : reply.body as String,
      reply.statusCode,
      headers: {
        Headers.contentTypeHeader: [
          isJson ? Headers.jsonContentType : 'text/html',
        ],
        for (final header in reply.headers.entries) header.key: [header.value],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
