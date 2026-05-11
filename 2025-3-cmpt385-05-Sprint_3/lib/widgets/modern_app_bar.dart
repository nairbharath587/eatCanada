import 'package:flutter/material.dart';
import 'site_selector.dart';

class ModernAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool showSiteSelector;
  final bool centerTitle;
  final bool showTitle;
  final Widget? customTitle;

  const ModernAppBar({
    super.key,
    required this.title,
    this.actions,
    this.leading,
    this.centerTitle = true,
    this.showSiteSelector = false,
    this.showTitle = true,
    this.customTitle,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Combine actions with SiteSelector if enabled
    final effectiveActions = <Widget>[];
    if (showSiteSelector) {
      effectiveActions.add(const SiteSelector());
    }
    if (actions != null) {
      effectiveActions.addAll(actions!);
    }

    return AppBar(
      title:
          customTitle ??
          (showTitle
              ? Text(
                  title,
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                    fontSize: 20,
                  ),
                )
              : const SizedBox.shrink()),
      centerTitle: centerTitle,
      backgroundColor: colorScheme.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: leading,
      actions: effectiveActions,
      iconTheme: IconThemeData(color: colorScheme.onSurface),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          // use `outline` which is available on stable ColorScheme; adjust if your SDK uses a different name
          color: colorScheme.outline.withOpacity(0.5),
          height: 1.0,
        ),
      ),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1.0);
}
