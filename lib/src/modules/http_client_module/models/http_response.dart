class HttpResponse {
  final int statusCode;
  final Map<String, String> headers;
  final dynamic body;

  HttpResponse({
    required this.statusCode,
    required this.headers,
    required this.body,
  });
}
