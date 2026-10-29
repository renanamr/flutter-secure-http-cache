import 'http_client_models.dart';

abstract interface class HttpClient {
  Future<HttpResponse> get(String endpoint, Map<String, dynamic>? queryParams, dynamic options);
  Future<HttpResponse> post(String endpoint, dynamic body, dynamic options);
  Future<HttpResponse> put(String endpoint, dynamic body, dynamic options);
  Future<HttpResponse> delete(String endpoint, dynamic options);
  Future<HttpResponse> patch(String endpoint, dynamic body, dynamic options);
  Future<void> configurePinning(List<dynamic> pins);
}
