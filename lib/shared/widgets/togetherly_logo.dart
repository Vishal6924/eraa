import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum TogetherlyLogoVariant { auto, light, dark, monochrome }

/// Renders the Togetherly vector logo with automatic or explicit theme variant.
class TogetherlyLogo extends StatelessWidget {
  const TogetherlyLogo({
    super.key,
    this.size = 64,
    this.variant = TogetherlyLogoVariant.auto,
  });

  final double size;
  final TogetherlyLogoVariant variant;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final assetPath = switch (variant) {
      TogetherlyLogoVariant.auto =>
        isDark
            ? 'assets/branding/togetherly_logo_dark.svg'
            : 'assets/branding/togetherly_logo_light.svg',
      TogetherlyLogoVariant.light =>
        'assets/branding/togetherly_logo_light.svg',
      TogetherlyLogoVariant.dark => 'assets/branding/togetherly_logo_dark.svg',
      TogetherlyLogoVariant.monochrome =>
        'assets/branding/togetherly_logo_monochrome.svg',
    };

    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      semanticsLabel: 'Togetherly logo',
    );
  }
}
