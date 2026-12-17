import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Mock plugin flutter_secure_storage (in-memory) untuk widget/unit test.
void mockSecureStorage() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final store = <String, String>{};
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
    final args = (call.arguments as Map<Object?, Object?>?) ?? const {};
    final key = args['key'] as String?;
    switch (call.method) {
      case 'write':
        store[key!] = args['value'] as String;
        return null;
      case 'read':
        return store[key];
      case 'delete':
        store.remove(key);
        return null;
      case 'deleteAll':
        store.clear();
        return null;
      case 'readAll':
        return Map<String, String>.of(store);
      case 'containsKey':
        return store.containsKey(key);
    }
    return null;
  });
}
