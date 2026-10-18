import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/layout/responsive_layout.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_card.dart';
import '../../../settings/presentation/appearance_settings_section.dart';
import '../controllers/onboarding_controller.dart';

/// Interactive onboarding flow introducing OKOA SEM's core principles,
/// customization, and privacy-first enforcement philosophy.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNext() {
    if (_currentPage < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _finishOnboarding();
    }
  }

  void _finishOnboarding() {
    ref.read(onboardingControllerProvider.notifier).completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLastPage = _currentPage == 3;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: ResponsiveLayout(
          child: Column(
            children: [
              // Top Bar with Skip Action
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Brand Logo/Title Indicator
                    Row(
                      children: [
                        Icon(
                          Icons.lock_clock,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        const Text(
                          'OKOA SEM',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.2,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                    AppButton.text(
                      key: const Key('onboarding_skip_button'),
                      label: 'Skip',
                      onPressed: _finishOnboarding,
                    ),
                  ],
                ),
              ),

              // Page View
              Expanded(
                child: PageView(
                  key: const Key('onboarding_page_view'),
                  controller: _pageController,
                  onPageChanged: (page) => setState(() => _currentPage = page),
                  children: [
                    _buildWelcomePage(context),
                    _buildCommitmentsPage(context),
                    _buildAppearancePage(context),
                    _buildPermissionsPage(context),
                  ],
                ),
              ),

              // Bottom Navigation & Page Indicator
              Padding(
                padding: AppSpacing.paddingMd,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Dot Page Indicators
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (index) {
                        final isSelected = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: isSelected ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : AppColors.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // Primary Action Button (Next or Get Started)
                    SizedBox(
                      width: double.infinity,
                      child: AppButton.primary(
                        key: const Key('onboarding_next_button'),
                        label: isLastPage ? 'Get Started' : 'Next',
                        onPressed: _onNext,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomePage(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      key: const Key('onboarding_page_0'),
      padding: AppSpacing.paddingLg,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: AppSpacing.xl),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.15),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.school_outlined,
              size: 52,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Text(
            'Welcome to OKOA SEM',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'The Self-Enforcing Management system designed specifically for students. Reclaim your focus, build deep-work habits, and achieve academic mastery.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommitmentsPage(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      key: const Key('onboarding_page_1'),
      padding: AppSpacing.paddingLg,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: AppSpacing.xl),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.15),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.timer_outlined,
              size: 52,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Text(
            'Strict Commitments & Overrides',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'Schedule strict study sessions in advance. When genuine emergencies happen, use controlled friction-based overrides that keep you accountable without punishing honest student needs.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppearancePage(BuildContext context) {
    return const SingleChildScrollView(
      key: Key('onboarding_page_2'),
      padding: AppSpacing.paddingLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: AppSpacing.md),
          Text(
            'Personalize Your Theme',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          SizedBox(height: AppSpacing.sm),
          Text(
            'Choose an accent color that resonates with your study vibe. You can customize this anytime from appearance settings.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
          SizedBox(height: AppSpacing.xl),
          AppearanceSettingsSection(),
        ],
      ),
    );
  }

  Widget _buildPermissionsPage(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      key: const Key('onboarding_page_3'),
      padding: AppSpacing.paddingLg,
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.xl),
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: theme.colorScheme.primary.withValues(alpha: 0.15),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            child: Icon(
              Icons.verified_user_outlined,
              size: 52,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          const Text(
            'Enforcement Permissions',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: AppSpacing.paddingMd,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.shield_outlined,
                      size: 20,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Text(
                      'Privacy-First Architecture',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'OKOA SEM requires Accessibility Service and App Usage monitoring to restrict distracting apps during active sessions.\n\nAll enforcement checks execute strictly on your device. We do not request native permissions now—you will be prompted only when you start your first active session.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
