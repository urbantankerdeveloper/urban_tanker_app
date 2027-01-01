import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final mapStyleProvider = FutureProvider<String>(
  (ref) => rootBundle.loadString('assets/map_style.json'),
);
