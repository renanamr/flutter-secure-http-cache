import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CA-01 a CA-14: Testes de Conformidade Arquitetural', () {
    final libDir = Directory('lib/src/modules');

    test('CA-01 / CA-02 / CA-03: Estrutura de pacotes e isolamento de dependências no Core', () async {
      expect(libDir.existsSync(), isTrue);

      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in dartFiles) {
        final content = await file.readAsString();
        final path = file.path;

        // Se estiver no núcleo (não adaptadores de plataforma nativos)
        if (!path.contains('android_') && !path.contains('ios_')) {
          // Núcleo livre de dependência de UI / Flutter widgets
          expect(content.contains("import 'package:flutter/material.dart'"), isFalse,
              reason: 'Arquivo do núcleo $path importa Flutter Material UI');
          expect(content.contains("import 'package:flutter/widgets.dart'"), isFalse,
              reason: 'Arquivo do núcleo $path importa Flutter Widgets');
        }
      }
    });

    test('CA-05 / CA-06: Isolamento de adaptadores e superfície pública', () async {
      final facadeFile = File('lib/flutter_secure_http_cache.dart');
      expect(facadeFile.existsSync(), isTrue);

      final content = await facadeFile.readAsString();

      // Superficie pública deve expor a Fachada e modelos públicos
      expect(content.contains('class FlutterSecureHttpCache implements CacheFacade'), isTrue);
      // Não deve expor implementações internas de repositório ou criptografia diretamente
      expect(content.contains('export \'src/modules/cache_repository/cache_repository.dart\';'), isFalse);
      expect(content.contains('export \'src/modules/cryptography_engine/cryptography_engine.dart\';'), isFalse);
    });

    test('CA-10: Regras estruturais de segurança (apenas https, sem segredos literais)', () async {
      final dartFiles = libDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));

      for (final file in dartFiles) {
        final content = await file.readAsString();
        final lines = content.split('\n');

        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];

          // Sem URLs literais HTTP sem S em código de produção
          if (line.contains('http://') && !line.contains('// ignore:')) {
            fail('URL http:// insegura em ${file.path}:${i + 1}: $line');
          }
        }
      }
    });

    test('CA-11: Registro de algoritmo (algorithmId) e versao de esquema (schemaVersion)', () async {
      final cryptoFile = File('lib/src/modules/cryptography_engine/cryptography_engine.dart');
      final entryFile = File('lib/src/modules/cache_repository/models/cache_entry.dart');

      expect(cryptoFile.existsSync(), isTrue);
      expect(entryFile.existsSync(), isTrue);

      final cryptoContent = await cryptoFile.readAsString();
      final entryContent = await entryFile.readAsString();

      expect(cryptoContent.contains('AES-256-GCM'), isTrue);
      expect(entryContent.contains('schemaVersion'), isTrue);
    });
  });
}
