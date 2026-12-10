import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class UrbanTankerBrandMark extends StatelessWidget {
  const UrbanTankerBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: AppColors.white,
        shape: BoxShape.circle,
      ),
      child: Image.asset(
        'assets/brand/urban-tanker-mark.png',
        fit: BoxFit.contain,
        semanticLabel: 'Urban Tanker',
      ),
    );
  }
}
