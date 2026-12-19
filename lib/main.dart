import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:hive/hive.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data/api.dart';
import 'data/store.dart';
import 'presentation/screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Hive.init((await getApplicationSupportDirectory()).path);
  final box = await Hive.openBox<String>('directory');
  final prefs = await Hive.openBox<String>('preferences');
  final mode = ThemeMode.values.firstWhere(
    (mode) => mode.name == prefs.get('theme'),
    orElse: () => ThemeMode.system,
  );
  final link = Connectivity();
  bool up(List<ConnectivityResult> results) =>
      results.any((v) => v != ConnectivityResult.none);
  final store = Store(
    box,
    Api(http.Client()),
    link.onConnectivityChanged.map(up).distinct(),
    online: up(await link.checkConnectivity()),
  );
  runApp(
    Orbit(
      store,
      initialTheme: mode,
      saveTheme: (mode) => prefs.put('theme', mode.name),
    ),
  );
}
