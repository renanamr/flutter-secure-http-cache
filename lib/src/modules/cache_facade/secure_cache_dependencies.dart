import '../cache_orchestrator/cache_orchestrator.dart';
import '../http_client_module/http_client.dart';
import '../key_management_module/key_manager.dart';
import '../root_integrity_validator/root_integrity_validator.dart';

class SecureCacheDependencies {
  final CacheOrchestrator cacheOrchestrator;
  final HttpClient httpClient;
  final KeyManager keyManager;
  final RootIntegrityValidator rootIntegrityValidator;

  const SecureCacheDependencies({
    required this.cacheOrchestrator,
    required this.httpClient,
    required this.keyManager,
    required this.rootIntegrityValidator,
  });
}