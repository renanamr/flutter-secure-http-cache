import 'package:flutter/material.dart';
import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Secure HTTP Cache Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final FlutterSecureHttpCache _cacheFacade;

  bool _isLoading = false;
  String _resultText = 'No request executed yet.';
  CacheOrigin? _cacheOrigin;
  bool _isCompromised = false;
  String _credentialStatus = 'None';

  final String _testEndpoint = 'https://jsonplaceholder.typicode.com/posts/1';

  @override
  void initState() {
    super.initState();
    _cacheFacade = FlutterSecureHttpCache(
      defaultConfig: const CacheDefaultConfig(
        ttlDuration: Duration(minutes: 5),
        maxStorageDuration: Duration(days: 1),
        cacheStrategy: CacheStrategy.networkFirstFallbackCache,
      ),
    );
    _checkDeviceIntegrity();
  }

  Future<void> _checkDeviceIntegrity() async {
    final compromised = await _cacheFacade.isDeviceCompromised();
    if (!mounted) return;
    setState(() {
      _isCompromised = compromised;
    });
  }

  Future<void> _executeRequest(CacheStrategy strategy) async {
    setState(() {
      _isLoading = true;
      _resultText = 'Fetching with $strategy...';
      _cacheOrigin = null;
    });

    try {
      final result = await _cacheFacade.get(
        endpoint: _testEndpoint,
        options: Options(
          cache: CacheOptions(
            strategy: strategy,
            ttlOverride: const Duration(minutes: 2),
            hasSensitiveData: true,
          ),
        ),
      );

      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _cacheOrigin = result.cacheOrigin;
        _resultText =
            'Status: ${result.statusCode}\nOrigin: ${result.cacheOrigin}\nBody: ${result.body}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _resultText = 'Error: ${e.toString()}';
      });
    }
  }

  Future<void> _testCredentialVault() async {
    const alias = 'user_token';
    const sampleToken = 'secure_bearer_token_987654321';

    await _cacheFacade.saveCredential(alias: alias, value: sampleToken);
    final fetched = await _cacheFacade.getCredential(alias);

    setState(() {
      _credentialStatus = 'Saved & Fetched: "$fetched"';
    });
  }

  Future<void> _clearCache() async {
    await _cacheFacade.deleteAllCache();
    setState(() {
      _resultText = 'Local cache cleared successfully.';
      _cacheOrigin = null;
    });
  }

  Color _getOriginColor(CacheOrigin? origin) {
    switch (origin) {
      case CacheOrigin.network:
        return Colors.blue;
      case CacheOrigin.cacheLocal:
        return Colors.green;
      case CacheOrigin.cacheFallback:
        return Colors.orange;
      case null:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Secure HTTP Cache'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Security Card
            Card(
              color: _isCompromised ? Colors.red.shade100 : Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    Icon(
                      _isCompromised ? Icons.warning : Icons.security,
                      color: _isCompromised ? Colors.red : Colors.green,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _isCompromised
                            ? 'Warning: Device is Compromised / Rooted'
                            : 'Device Integrity Valid (Not Compromised)',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: _isCompromised ? Colors.red.shade900 : Colors.green.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Strategies Section
            const Text(
              'Test Caching Strategies:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _executeRequest(CacheStrategy.cacheFirst),
                  icon: const Icon(Icons.flash_on),
                  label: const Text('cacheFirst'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _executeRequest(CacheStrategy.networkFirstFallbackCache),
                  icon: const Icon(Icons.cloud_download),
                  label: const Text('networkFirstFallback'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _executeRequest(CacheStrategy.networkOnly),
                  icon: const Icon(Icons.wifi),
                  label: const Text('networkOnly'),
                ),
                ElevatedButton.icon(
                  onPressed: _isLoading
                      ? null
                      : () => _executeRequest(CacheStrategy.cacheOnly),
                  icon: const Icon(Icons.storage),
                  label: const Text('cacheOnly'),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Results Card
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Response:',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        if (_cacheOrigin != null)
                          Chip(
                            label: Text(
                              _cacheOrigin.toString().split('.').last,
                              style: const TextStyle(color: Colors.white),
                            ),
                            backgroundColor: _getOriginColor(_cacheOrigin),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_isLoading)
                      const Center(child: CircularProgressIndicator())
                    else
                      Text(
                        _resultText,
                        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Vault & Utils Section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Vault & Storage Actions:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text('Vault Token: $_credentialStatus'),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: _testCredentialVault,
                          child: const Text('Test KeyStore/Keychain'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _clearCache,
                          child: const Text('Clear Local Cache'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
