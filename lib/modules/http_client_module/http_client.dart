import 'http_client_models.dart';

abstract interface class HttpClient {
  Future<HttpResponse> get({required String endpoint, Map<String, dynamic>? queryParams, dynamic options});
  Future<HttpResponse> post({required String endpoint, required dynamic body, dynamic options});
  Future<HttpResponse> put({required String endpoint, required dynamic body, dynamic options});
  Future<HttpResponse> delete({required String endpoint, dynamic options});
  Future<HttpResponse> patch({required String endpoint, required dynamic body, dynamic options});
  Future<void> configurePinning(List<dynamic> pins);
}

class HttpClientImpl implements HttpClient {
  HttpClientImpl();

  @override
  Future<HttpResponse> get({required String endpoint, Map<String, dynamic>? queryParams, dynamic options}) => throw UnimplementedError();

  @override
  Future<HttpResponse> post({required String endpoint, required dynamic body, dynamic options}) => throw UnimplementedError();

  @override
  Future<HttpResponse> put({required String endpoint, required dynamic body, dynamic options}) => throw UnimplementedError();

  @override
  Future<HttpResponse> delete({required String endpoint, dynamic options}) => throw UnimplementedError();

  @override
  Future<HttpResponse> patch({required String endpoint, required dynamic body, dynamic options}) => throw UnimplementedError();

  @override
  Future<void> configurePinning(List<dynamic> pins) => throw UnimplementedError();
}
