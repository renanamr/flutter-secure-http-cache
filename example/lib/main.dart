import 'package:flutter/material.dart';
import 'dart:async';

import 'package:flutter_secure_http_cache/flutter_secure_http_cache.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool _isCompromised = false;

  @override
  void initState() {
    super.initState();
    checkRoot();
  }

  Future<void> checkRoot() async {
    final RootIntegrityValidator validator = AndroidRootDetector();
    final compromised = await validator.isDeviceCompromised();
    if (!mounted) return;
    setState(() {
      _isCompromised = compromised;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Secure HTTP Cache Example')),
        body: Center(child: Text('Device Compromised: $_isCompromised\n')),
      ),
    );
  }
}
