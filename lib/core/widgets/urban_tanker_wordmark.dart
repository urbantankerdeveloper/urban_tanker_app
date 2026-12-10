import 'package:material_ui/material_ui.dart';

class UrbanTankerWordmark extends StatelessWidget {
  const UrbanTankerWordmark({
    this.isOnDark = false,
    this.height = 26,
    super.key,
  });

  final bool isOnDark;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      isOnDark
          ? 'assets/brand/urban-tanker-wordmark-white.webp'
          : 'assets/brand/urban-tanker-wordmark.webp',
      height: height,
      fit: BoxFit.contain,
      semanticLabel: 'Urban Tanker',
    );
  }
}
