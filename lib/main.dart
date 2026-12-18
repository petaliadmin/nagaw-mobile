import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Caisse tenue à une main : portrait uniquement.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const NagawApp());
}
