import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_http_cache/src/modules/http_client_module/models/http_response.dart';
import 'models/cacheable_data.dart';

abstract interface class DataSerializer {
  Future<CacheableData> toCacheable(HttpResponse httpResponse);
  Future<dynamic> fromCacheable(CacheableData data);
}

class DataSerializerImpl implements DataSerializer {
  DataSerializerImpl();

  @override
  Future<CacheableData> toCacheable(HttpResponse httpResponse) async{
    try{
      final json = jsonEncode(httpResponse.body);
      return CacheableData(
        rawBytes: utf8.encode(json),
        contentType: 'application/json',
      );
    }catch(e){
      debugPrint("Erro na serialização: ${e.toString()}");
      rethrow;
    }
  }

  @override
  Future<dynamic> fromCacheable(CacheableData data) async {
    final json = utf8.decode(data.rawBytes);
    return jsonDecode(json);
  }
}
