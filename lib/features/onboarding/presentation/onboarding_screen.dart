import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../shared/providers/theme_provider.dart';
import '../../../shared/widgets/gradient_button.dart';
import '../../../shared/widgets/togetherly_logo.dart';

class _OnboardingSlide {
  const _OnboardingSlide({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
}

/// Three-step onboarding introducing Togetherly's core values.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      icon: Icons.wb_sunny_outlined,
      accentColor: AppColors.primary,
      title: 'Shared Daily Routines',
      subtitle:
          'Organize your day with gentle structure and share selected habits with your partner to encourage each other.',
    ),
    _OnboardingSlide(
      icon: Icons.alarm_rounded,
      accentColor: AppColors.secondary,
      title: 'Thoughtful Alarms & Reminders',
      subtitle:
          'Timezone-aware alarms and caring check-ins help you stay on track without feeling overwhelmed.',
    ),
    _OnboardingSlide(
      icon: Icons.verified_user_outlined,
      accentColor: AppColors.accent,
      title: 'Private & Consent-First',
      subtitle:
          'Every shared routine and live location session requires mutual approval. Your space belongs only to the two of you.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool(AppConstants.onboardingCompleteKey, true);
    if (!mounted) return;
    context.go('/login');
  }

  void _nextPage() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: AppConstants.animMedium,
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.spacingLg),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const TogetherlyLogo(size: 36),
                  TextButton(
                    onPressed: _completeOnboarding,
                    child: const Text('Skip'),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (index) => setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    final slide = _slides[index];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: slide.accentColor.withValues(alpha: 0.14),
                            border: Border.all(
                              color: slide.accentColor.withValues(alpha: 0.32),
                              width: 1.5,
                            ),
                          ),
                          child: Icon(
                            slide.icon,
                            size: 64,
                            color: slide.accentColor,
                          ),
                        ),
                        const SizedBox(height: AppConstants.spacingXl),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: context.textTheme.headlineLarge,
                        ),
                        const SizedBox(height: AppConstants.spacingMd),
                        Text(
                          slide.subtitle,
                          textAlign: TextAlign.center,
                          style: context.textTheme.bodyLarge?.copyWith(
                            color: context.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (index) {
                  final active = index == _currentPage;
                  return AnimatedContainer(
                    duration: AppConstants.animFast,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active
                          ? AppColors.primary
                          : context.colorScheme.outline,
                      borderRadius: BorderRadius.circular(
                        AppConstants.radiusPill,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppConstants.spacingLg),
              GradientButton(
                label: isLast ? 'Get Started' : 'Continue',
                onPressed: _nextPage,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
