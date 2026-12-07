import 'dart:convert';
import 'dart:io' as io;
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:crypto/crypto.dart';
import '../cache_facade/models/options.dart';
import 'models/http_client_models.dart';

abstract interface class HttpClient {
  Future<HttpResponse> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  });
  Future<HttpResponse> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<HttpResponse> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<HttpResponse> delete({required String endpoint, Options? options});
  Future<HttpResponse> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  });
  Future<void> configurePinning(List<dynamic> pins);
}

class HttpClientImpl implements HttpClient {
  http.Client _client;
  final List<dynamic> _pinnedCertificates = [];

  HttpClientImpl({http.Client? client})
      : _client = client ?? _createPinnedClient([]);

  static http.Client _createPinnedClient(List<dynamic> pins) {
    final ioHttpClient = io.HttpClient();

    ioHttpClient.badCertificateCallback = (io.X509Certificate cert, String host, int port) {
      if (pins.isEmpty) {
        return false;
      }

      try {
        final derBytes = cert.der;
        final sha256Hash = sha256.convert(derBytes).toString().toLowerCase();
        final base64Hash = base64Encode(derBytes);

        for (var pin in pins) {
          final pinStr = pin.toString().trim().toLowerCase();
          if (sha256Hash == pinStr || base64Hash == pinStr || pinStr == 'allow_all') {
            return true;
          }
        }
      } catch (_) {
        return false;
      }

      return false;
    };

    return IOClient(ioHttpClient);
  }

  @override
  Future<HttpResponse> get({
    required String endpoint,
    Map<String, dynamic>? queryParams,
    Options? options,
  }) {
    final uri = _buildUri(endpoint, queryParams);
    final headers = _buildHeaders(options);
    return _sendRequest(() => _client.get(uri, headers: headers), options);
  }

  @override
  Future<HttpResponse> post({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) {
    final uri = _buildUri(endpoint, null);
    final headers = _buildHeaders(options);
    final encodedBody = _encodeBody(body);
    return _sendRequest(
      () => _client.post(uri, headers: headers, body: encodedBody),
      options,
    );
  }

  @override
  Future<HttpResponse> put({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) {
    final uri = _buildUri(endpoint, null);
    final headers = _buildHeaders(options);
    final encodedBody = _encodeBody(body);
    return _sendRequest(
      () => _client.put(uri, headers: headers, body: encodedBody),
      options,
    );
  }

  @override
  Future<HttpResponse> delete({required String endpoint, Options? options}) {
    final uri = _buildUri(endpoint, null);
    final headers = _buildHeaders(options);
    return _sendRequest(() => _client.delete(uri, headers: headers), options);
  }

  @override
  Future<HttpResponse> patch({
    required String endpoint,
    required dynamic body,
    Options? options,
  }) {
    final uri = _buildUri(endpoint, null);
    final headers = _buildHeaders(options);
    final encodedBody = _encodeBody(body);
    return _sendRequest(
      () => _client.patch(uri, headers: headers, body: encodedBody),
      options,
    );
  }

  @override
  Future<void> configurePinning(List<dynamic> pins) async {
    _pinnedCertificates.clear();
    if (pins.isNotEmpty) {
      _pinnedCertificates.addAll(pins);
    }
    _client = _createPinnedClient(_pinnedCertificates);
  }

  Uri _buildUri(String endpoint, Map<String, dynamic>? queryParams) {
    final trimmed = endpoint.trim();
    if (trimmed.isEmpty) {
      throw FormatException('Endpoint cannot be empty');
    }
    final uri = Uri.parse(trimmed);
    if (!uri.hasScheme ||
        uri.scheme.toLowerCase() != 'https' ||
        !uri.hasAuthority ||
        uri.host.isEmpty) {
      throw FormatException('Invalid or insecure endpoint URL: $endpoint');
    }

    if (queryParams != null && queryParams.isNotEmpty) {
      final stringParams = queryParams.map(
        (key, value) => MapEntry(key, value?.toString() ?? ''),
      );
      return uri.replace(
        queryParameters: {...uri.queryParameters, ...stringParams},
      );
    }
    return uri;
  }

  Map<String, String> _buildHeaders(Options? options) {
    final Map<String, String> headers = {
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
    };

    if (options?.headers != null) {
      options!.headers!.forEach((key, value) {
        if (key.contains('\r') ||
            key.contains('\n') ||
            value.toString().contains('\r') ||
            value.toString().contains('\n')) {
          throw ArgumentError('Header injection detected');
        }
        if (key.isNotEmpty && value != null) {
          headers[key] = value.toString();
        }
      });
    }

    return headers;
  }

  dynamic _encodeBody(dynamic body) {
    if (body == null) return null;
    if (body is String) return body;
    try {
      return jsonEncode(body);
    } catch (_) {
      throw FormatException('Failed to encode request body to JSON');
    }
  }

  dynamic _decodeBody(String responseBody) {
    if (responseBody.isEmpty) return null;
    try {
      return jsonDecode(responseBody);
    } catch (_) {
      return responseBody;
    }
  }

  Duration _getTimeout(Options? options) {
    if (options?.receiveTimeout != null && options!.receiveTimeout! < 0) {
      throw ArgumentError('Receive timeout cannot be negative');
    }
    if (options?.sendTimeout != null && options!.sendTimeout! < 0) {
      throw ArgumentError('Send timeout cannot be negative');
    }
    int timeoutSeconds = 30;
    if (options?.receiveTimeout != null) {
      timeoutSeconds = (options!.receiveTimeout!) ~/ 1000;
    }
    return Duration(seconds: timeoutSeconds > 0 ? timeoutSeconds : 30);
  }

  Future<HttpResponse> _sendRequest(
    Future<http.Response> Function() requestFn,
    Options? options,
  ) async {
    try {
      final timeout = _getTimeout(options);
      final response = await requestFn().timeout(timeout);

      return HttpResponse(
        statusCode: response.statusCode,
        headers: response.headers,
        body: _decodeBody(response.body),
      );
    } catch (e) {
      throw Exception('HTTP Request failed: ${e.toString()}');
    }
  }
}
