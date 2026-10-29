import 'cacheable_data.dart';

abstract interface class DataSerializerAndClassifier {
  Future<CacheableData> toCacheable(String json);
  Future<String> fromCacheable(CacheableData data);
}
