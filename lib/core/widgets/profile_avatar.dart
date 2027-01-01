import 'package:material_ui/material_ui.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    required this.name,
    this.imageUrl,
    this.radius = 20,
    this.backgroundColor = const Color(0xFFE8F6F8),
    this.foregroundColor = const Color(0xFF007C91),
    super.key,
  });

  final String name;
  final String? imageUrl;
  final double radius;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final trimmedName = name.trim();
    final words = trimmedName
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? ''
        : '${words.first.substring(0, 1)}${words.length > 1 ? words.last.substring(0, 1) : ''}'
              .toUpperCase();

    final url = imageUrl?.trim();
    final fallback = initials.isEmpty
        ? Icon(
            Icons.person_outline_rounded,
            size: radius,
            color: foregroundColor,
          )
        : Text(
            initials,
            style: TextStyle(
              color: foregroundColor,
              fontSize: radius * 0.78,
              fontWeight: FontWeight.w700,
            ),
          );

    return Semantics(
      label: trimmedName.isEmpty ? 'Profile' : 'Profile for $trimmedName',
      image: true,
      child: CircleAvatar(
        radius: radius,
        backgroundColor: backgroundColor,
        child: url == null || url.isEmpty
            ? fallback
            : ClipOval(
                child: SizedBox(
                  width: radius * 2,
                  height: radius * 2,
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    cacheWidth: (radius * 2 * MediaQuery.devicePixelRatioOf(context))
                        .round(),
                    cacheHeight:
                        (radius * 2 * MediaQuery.devicePixelRatioOf(context))
                            .round(),
                    errorBuilder: (context, error, stackTrace) =>
                        Center(child: fallback),
                  ),
                ),
              ),
      ),
    );
  }
}
