import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/togetherly_logo.dart';

/// Branded About Togetherly screen.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About Togetherly')),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.spacingLg),
        children: [
          const SizedBox(height: AppConstants.spacingMd),
          const Center(child: TogetherlyLogo(size: 96)),
          const SizedBox(height: AppConstants.spacingMd),
          Text(
            AppConstants.appName,
            textAlign: TextAlign.center,
            style: context.textTheme.headlineLarge,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            AppConstants.tagline,
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppConstants.spacingXs),
          Text(
            'Version ${AppConstants.appVersion}',
            textAlign: TextAlign.center,
            style: context.textTheme.bodySmall,
          ),
          const SizedBox(height: AppConstants.spacingXl),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Built on Mutual Consent & Care',
                  style: context.textTheme.titleMedium,
                ),
                const SizedBox(height: AppConstants.spacingSm),
                Text(
                  'Togetherly is a private space for two partners to support each other’s daily routines, share thoughtful reminders, and stay connected with complete transparency.',
                  style: context.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
