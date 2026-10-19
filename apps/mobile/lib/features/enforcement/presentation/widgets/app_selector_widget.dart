import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/platform_providers.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_shapes.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_text_field.dart';

/// Data model representing an application in the selector list.
class ApplicationItem {
  final String packageName;
  final String appName;
  final bool isMissing;

  const ApplicationItem({
    required this.packageName,
    required this.appName,
    this.isMissing = false,
  });
}

/// A searchable, scrollable widget for selecting installed applications.
///
/// Uses the immutable [packageName] as the primary identifier, completely
/// decoupled from the user-facing [appName].
///
/// Gracefully handles missing or uninstalled applications previously stored
/// in task configurations without crashing.
class AppSelectorWidget extends ConsumerStatefulWidget {
  final Set<String> initialSelectedPackages;
  final ValueChanged<Set<String>> onSelectionChanged;
  final List<Map<String, String>>? customInstalledApps;

  const AppSelectorWidget({
    super.key,
    required this.initialSelectedPackages,
    required this.onSelectionChanged,
    this.customInstalledApps,
  });

  @override
  ConsumerState<AppSelectorWidget> createState() => _AppSelectorWidgetState();
}

class _AppSelectorWidgetState extends ConsumerState<AppSelectorWidget> {
  late final TextEditingController _searchController;
  late final Set<String> _selectedPackages;
  Set<String>? _cachedMissingPackages;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
    _selectedPackages = Set<String>.from(widget.initialSelectedPackages);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _togglePackage(String packageName) {
    setState(() {
      if (_selectedPackages.contains(packageName)) {
        _selectedPackages.remove(packageName);
      } else {
        _selectedPackages.add(packageName);
      }
    });
    widget.onSelectionChanged(Set<String>.unmodifiable(_selectedPackages));
  }

  @override
  Widget build(BuildContext context) {
    if (widget.customInstalledApps != null) {
      return _buildContent(widget.customInstalledApps!);
    }

    final appsAsync = ref.watch(installedApplicationsProvider);

    return appsAsync.when(
      loading: () => const Center(
        child: Padding(
          padding: AppSpacing.paddingXl,
          child: CircularProgressIndicator(),
        ),
      ),
      error: (err, _) => Center(
        child: Padding(
          padding: AppSpacing.paddingLg,
          child: Text(
            'Unable to query installed applications: $err',
            style: const TextStyle(color: AppColors.error),
            textAlign: TextAlign.center,
          ),
        ),
      ),
      data: (apps) => _buildContent(apps),
    );
  }

  Widget _buildContent(List<Map<String, String>> installedList) {
    final installedPackageSet = installedList
        .map((a) => a['packageName'] ?? '')
        .where((pkg) => pkg.isNotEmpty)
        .toSet();

    _cachedMissingPackages ??= widget.initialSelectedPackages.difference(
      installedPackageSet,
    );

    // Build the complete list of ApplicationItem
    final List<ApplicationItem> allItems = [];

    // 1. Missing packages from initial selection
    for (final missingPkg in _cachedMissingPackages!) {
      allItems.add(
        ApplicationItem(
          packageName: missingPkg,
          appName: 'Missing / Uninstalled App ($missingPkg)',
          isMissing: true,
        ),
      );
    }

    // 2. Installed packages
    for (final app in installedList) {
      final pkg = app['packageName'] ?? '';
      if (pkg.isNotEmpty) {
        allItems.add(
          ApplicationItem(
            packageName: pkg,
            appName: app['appName'] ?? pkg,
            isMissing: false,
          ),
        );
      }
    }

    // Filter by search query
    final query = _searchController.text.trim().toLowerCase();
    final filteredItems = allItems.where((item) {
      if (query.isEmpty) return true;
      return item.appName.toLowerCase().contains(query) ||
          item.packageName.toLowerCase().contains(query);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: AppTextField(
            key: const Key('app_selector_search_input'),
            controller: _searchController,
            hintText: 'Search applications...',
            prefixIcon: const Icon(
              Icons.search,
              color: AppColors.textSecondary,
            ),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(
                      Icons.clear,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () {
                      setState(() {
                        _searchController.clear();
                      });
                    },
                  )
                : null,
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${filteredItems.length} application${filteredItems.length == 1 ? '' : 's'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                '${_selectedPackages.length} selected',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ),
        const Divider(color: AppColors.border, height: AppSpacing.md),
        Expanded(
          child: filteredItems.isEmpty
              ? Center(
                  child: Padding(
                    padding: AppSpacing.paddingLg,
                    child: Text(
                      query.isEmpty
                          ? 'No applications available.'
                          : 'No applications match "$query".',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              : ListView.separated(
                  itemCount: filteredItems.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: AppColors.border, height: 1),
                  itemBuilder: (context, index) {
                    final item = filteredItems[index];
                    final isSelected = _selectedPackages.contains(
                      item.packageName,
                    );

                    return ListTile(
                      key: Key('app_item_tile_${item.packageName}'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: 2,
                      ),
                      leading: Icon(
                        item.isMissing
                            ? Icons.warning_amber_rounded
                            : Icons.apps_outlined,
                        color: item.isMissing
                            ? AppColors.warning
                            : AppColors.accent,
                      ),
                      title: Text(
                        item.appName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: item.isMissing
                              ? AppColors.warning
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        item.isMissing
                            ? 'Package not found on device'
                            : item.packageName,
                        style: TextStyle(
                          fontSize: 12,
                          color: item.isMissing
                              ? AppColors.warning.withValues(alpha: 0.8)
                              : AppColors.textSecondary,
                        ),
                      ),
                      trailing: Checkbox(
                        key: Key('app_item_checkbox_${item.packageName}'),
                        value: isSelected,
                        activeColor: AppColors.accent,
                        onChanged: (_) => _togglePackage(item.packageName),
                      ),
                      onTap: () => _togglePackage(item.packageName),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// Standard modal bottom sheet launcher for application selection.
Future<Set<String>?> showAppSelectorModal({
  required BuildContext context,
  required Set<String> initialSelectedPackages,
  String title = 'Select Applications',
  List<Map<String, String>>? customInstalledApps,
}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppShapes.dialogRadiusValue),
      ),
    ),
    builder: (modalContext) {
      Set<String> currentSelection = Set<String>.from(initialSelectedPackages);

      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(modalContext).viewInsets.bottom,
          ),
          child: SizedBox(
            height: MediaQuery.of(modalContext).size.height * 0.8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => Navigator.of(modalContext).pop(),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: AppSelectorWidget(
                    initialSelectedPackages: initialSelectedPackages,
                    customInstalledApps: customInstalledApps,
                    onSelectionChanged: (updated) {
                      currentSelection = updated;
                    },
                  ),
                ),
                Padding(
                  padding: AppSpacing.paddingMd,
                  child: AppButton.primary(
                    key: const Key('app_selector_done_button'),
                    label: 'Done',
                    onPressed: () =>
                        Navigator.of(modalContext).pop(currentSelection),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
