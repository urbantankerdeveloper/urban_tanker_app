import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('urban_tanker/order_alert');

Future<void> playNewOrderSound() async {
  try {
    final audio = await rootBundle.load('assets/audio/new_order_alert.wav');
    final bytes = audio.buffer.asUint8List(
      audio.offsetInBytes,
      audio.lengthInBytes,
    );
    await _channel.invokeMethod<void>('play', bytes);
  } on PlatformException catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'new order alert',
        context: ErrorDescription('while playing the order notification sound'),
      ),
    );
    await SystemSound.play(SystemSoundType.alert);
  } on MissingPluginException catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'new order alert',
        context: ErrorDescription('while playing the order notification sound'),
      ),
    );
    await SystemSound.play(SystemSoundType.alert);
  }
}
