import 'models/cacheable_data.dart';

abstract interface class DataSerializerAndClassifier {
  Future<CacheableData> toCacheable(String json);
  Future<String> fromCacheable(CacheableData data);
}

class DataSerializerAndClassifierImpl implements DataSerializerAndClassifier {
  DataSerializerAndClassifierImpl();

  @override
  Future<CacheableData> toCacheable(String json) => throw UnimplementedError();

  @override
  Future<String> fromCacheable(CacheableData data) => throw UnimplementedError();
}
