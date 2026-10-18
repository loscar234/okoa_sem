import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/theme_controller.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/section_heading.dart';

/// Descriptor for a curated accent color option.
class CuratedAccentColor {
  final String name;
  final Color color;

  const CuratedAccentColor({required this.name, required this.color});
}

/// Curated selection of spatial dark accent colors designed for academic focus.
const List<CuratedAccentColor> curatedAccentColors = [
  CuratedAccentColor(name: 'Pink', color: Color(0xFFF472B6)),
  CuratedAccentColor(name: 'Purple', color: Color(0xFFA855F7)),
  CuratedAccentColor(name: 'Blue', color: Color(0xFF3B82F6)),
  CuratedAccentColor(name: 'Teal', color: Color(0xFF14B8A6)),
  CuratedAccentColor(name: 'Green', color: Color(0xFF22C55E)),
  CuratedAccentColor(name: 'Orange', color: Color(0xFFF97316)),
  CuratedAccentColor(name: 'Red', color: Color(0xFFEF4444)),
  CuratedAccentColor(name: 'Yellow', color: Color(0xFFEAB308)),
];

/// Settings UI component allowing users to customize and persist their preferred accent color.
class AppearanceSettingsSection extends ConsumerWidget {
  const AppearanceSettingsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentAccent =
        ref.watch(themeControllerProvider).value ?? AppColors.accent;

    return AppCard(
      padding: AppSpacing.paddingMd,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading(
            title: 'Appearance & Accent',
            description: 'Personalize your academic focus environment',
          ),
          const SizedBox(height: AppSpacing.md),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: curatedAccentColors.map((option) {
                final isSelected =
                    currentAccent.toARGB32() == option.color.toARGB32();

                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: Semantics(
                    label: '${option.name} accent color',
                    selected: isSelected,
                    button: true,
                    child: Tooltip(
                      message: option.name,
                      child: InkWell(
                        key: Key('accent_color_${option.name.toLowerCase()}'),
                        onTap: () {
                          ref
                              .read(themeControllerProvider.notifier)
                              .updateAccentColor(option.color);
                        },
                        borderRadius: BorderRadius.circular(22),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: option.color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.border,
                              width: isSelected ? 2.5 : 1.5,
                            ),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: option.color.withValues(
                                        alpha: 0.45,
                                      ),
                                      blurRadius: 8,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : null,
                          ),
                          child: isSelected
                              ? const Center(
                                  child: Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
