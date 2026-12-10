import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/urban_tanker_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(
    fileName: 'assets/config/default.env',
    overrideWithFiles: const ['assets/config/runtime.env'],
    isOptional: true,
  );
  runApp(const ProviderScope(child: UrbanTankerApp()));
}
