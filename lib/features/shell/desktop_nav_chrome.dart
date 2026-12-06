import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/app_config.dart';
import '../../core/brand/kuro_mark.dart';
import '../../core/di/injector.dart';
import '../../core/mode/content_mode.dart';
import '../../core/mode/content_mode_cubit.dart';
import '../../core/profiles/viewer_profile.dart';
import '../../core/profiles/viewer_profile_avatar.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/ui_style_prefs.dart';
import '../../core/ui/nav_prefs.dart';
import '../../core/zmode/zmode_prefs.dart';
import '../../l10n/ui_strings.dart';
import '../auth/auth_cubit.dart';
import 'dock_icons.dart';
import 'mode_bar.dart';

Widget buildDesktopNavIcon(
  DockTab tab, {
  required bool selected,
  double size = 21,
}) {
  final color = selected ? AppColors.accent : AppColors.textSecondary;
  if (tab == DockTab.profile) {
    final profile = sl.isRegistered<ViewerProfileStore>()
        ? sl<ViewerProfileStore>().activeProfile
        : null;
    if (profile != null) {
      return Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? AppColors.accent : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: ClipOval(
          child: ProfileAvatarFace(
            profile: profile,
            photoUrl: profilePhotoForFace(
              profile: profile,
              accountPhotoUrl: sl.isRegistered<AuthCubit>()
                  ? sl<AuthCubit>().state.avatarUrl
                  : null,
            ),
            iconSize: size * 0.82,
            photoDiameter: size + 4,
          ),
        ),
      );
    }
    return Icon(Icons.person_outline_rounded, color: color, size: size);
  }
  final glyph = dockGlyphFor(tab);
  if (glyph != null) {
    return DockIcon(glyph, color: color, filled: selected, size: size);
  }
  final fallback = switch (tab) {
    DockTab.downloads => (Icons.download_outlined, Icons.download_rounded),
    DockTab.history => (Icons.history_outlined, Icons.history_rounded),
    DockTab.sources => (Icons.extension_outlined, Icons.extension_rounded),
    _ => (Icons.circle_outlined, Icons.circle),
  };
  return Icon(selected ? fallback.$2 : fallback.$1, color: color, size: size);
}

String _modeLabel(
  BuildContext context,
  ContentMode mode,
  StreamKind kind,
) {
  for (final choice in modeChoices) {
    if (choice.mode == mode &&
        (mode != ContentMode.anime || choice.kind == kind)) {
      return choice.label(context);
    }
  }
  return kAppName;
}

/// Obsidian left sidebar navigation rail for Windows desktop.
class DesktopSideRail extends StatelessWidget {
  const DesktopSideRail({
    super.key,
    required this.tabs,
    required this.active,
    required this.onSelected,
    required this.onOpenSettings,
    required this.modesEnabled,
    required this.onModeSelected,
    this.collapsedOverride,
    this.onToggleCollapse,
  });

  final List<DockTab> tabs;
  final DockTab active;
  final ValueChanged<DockTab> onSelected;
  final VoidCallback onOpenSettings;
  final bool modesEnabled;
  final Future<void> Function(ContentMode mode, StreamKind kind) onModeSelected;
  final bool? collapsedOverride;
  final VoidCallback? onToggleCollapse;

  @override
  Widget build(BuildContext context) {
    final collapsed = collapsedOverride ?? UiStylePrefs.sidebarCollapsed;
    final toggleCollapse =
        onToggleCollapse ?? () => UiStylePrefs.setSidebarCollapsed(!collapsed);
    final railRadius = UiStylePrefs.radius(12);
    final bg = UiStylePrefs.cardFill(AppColors.surface);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      width: collapsed ? 74 : 212,
      decoration: BoxDecoration(
        color: bg,
        border: const Border(
          right: BorderSide(color: AppColors.hairline, width: 1),
        ),
      ),
      child: SafeArea(
        right: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: collapsed ? 10 : 12,
            vertical: 14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Brand header + collapse toggle
              Row(
                mainAxisAlignment: collapsed
                    ? MainAxisAlignment.center
                    : MainAxisAlignment.spaceBetween,
                children: [
                  if (!collapsed) ...[
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: KuroWordmark(markSize: 26, fontSize: 15),
                    ),
                    IconButton(
                      tooltip: 'Collapse sidebar',
                      visualDensity: VisualDensity.compact,
                      onPressed: toggleCollapse,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ] else
                    IconButton(
                      tooltip: 'Expand sidebar',
                      onPressed: toggleCollapse,
                      icon: const KuroMarkView(size: 26),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: AppColors.hairline, height: 1),
              const SizedBox(height: 12),

              // Primary destinations
              Expanded(
                child: ListView(
                  children: [
                    for (final tab in tabs) ...[
                      _SideRailTile(
                        label: tab.localizedLabel(context),
                        selected: tab == active,
                        collapsed: collapsed,
                        radius: railRadius,
                        icon: buildDesktopNavIcon(
                          tab,
                          selected: tab == active,
                        ),
                        onTap: () => onSelected(tab),
                      ),
                      SizedBox(height: UiStylePrefs.spacing(4)),
                    ],
                  ],
                ),
              ),

              if (modesEnabled && sl.isRegistered<ContentModeCubit>()) ...[
                const Divider(color: AppColors.hairline, height: 1),
                const SizedBox(height: 10),
                _DesktopModePickerButton(
                  collapsed: collapsed,
                  radius: railRadius,
                  onModeSelected: onModeSelected,
                ),
                const SizedBox(height: 6),
              ],

              _SideRailTile(
                label: 'Settings',
                selected: false,
                collapsed: collapsed,
                radius: railRadius,
                icon: const Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
                onTap: onOpenSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SideRailTile extends StatefulWidget {
  const _SideRailTile({
    required this.label,
    required this.selected,
    required this.collapsed,
    required this.radius,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool collapsed;
  final double radius;
  final Widget icon;
  final VoidCallback onTap;

  @override
  State<_SideRailTile> createState() => _SideRailTileState();
}

class _SideRailTileState extends State<_SideRailTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? AppColors.accent.withValues(alpha: 0.14)
        : _hovered
        ? Colors.white.withValues(alpha: 0.05)
        : Colors.transparent;
    final fg = widget.selected ? AppColors.textPrimary : AppColors.textSecondary;

    final tile = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: EdgeInsets.symmetric(
            horizontal: widget.collapsed ? 0 : 12,
            vertical: UiStylePrefs.spacing(10),
          ),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(widget.radius),
            border: widget.selected
                ? Border.all(
                    color: AppColors.accent.withValues(alpha: 0.32),
                  )
                : null,
          ),
          child: widget.collapsed
              ? Center(child: widget.icon)
              : Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 3,
                      height: widget.selected ? 18 : 0,
                      margin: EdgeInsets.only(right: widget.selected ? 10 : 0),
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    widget.icon,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body.copyWith(
                          color: fg,
                          fontSize: 13.8,
                          fontWeight: widget.selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
    if (widget.collapsed) {
      return Tooltip(message: widget.label, child: tile);
    }
    return tile;
  }
}

/// Obsidian horizontal top bar navigation layout for desktop.
class DesktopTopBar extends StatelessWidget {
  const DesktopTopBar({
    super.key,
    required this.tabs,
    required this.active,
    required this.onSelected,
    required this.onOpenSettings,
    required this.modesEnabled,
    required this.onModeSelected,
  });

  final List<DockTab> tabs;
  final DockTab active;
  final ValueChanged<DockTab> onSelected;
  final VoidCallback onOpenSettings;
  final bool modesEnabled;
  final Future<void> Function(ContentMode mode, StreamKind kind) onModeSelected;

  @override
  Widget build(BuildContext context) {
    final radius = UiStylePrefs.radius(12);
    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: UiStylePrefs.cardFill(AppColors.surface),
        border: const Border(
          bottom: BorderSide(color: AppColors.hairline, width: 1),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          const KuroWordmark(markSize: 25, fontSize: 15),
          const SizedBox(width: 24),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final tab in tabs) ...[
                    _TopBarTabPill(
                      label: tab.localizedLabel(context),
                      selected: tab == active,
                      radius: radius,
                      icon: buildDesktopNavIcon(
                        tab,
                        selected: tab == active,
                        size: 19,
                      ),
                      onTap: () => onSelected(tab),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ),
          if (modesEnabled && sl.isRegistered<ContentModeCubit>()) ...[
            const SizedBox(width: 8),
            _DesktopModePickerButton(
              collapsed: false,
              compactTopBar: true,
              radius: radius,
              onModeSelected: onModeSelected,
            ),
          ],
          const SizedBox(width: 6),
          IconButton(
            tooltip: 'Settings',
            onPressed: onOpenSettings,
            icon: const Icon(
              Icons.tune_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

class _TopBarTabPill extends StatefulWidget {
  const _TopBarTabPill({
    required this.label,
    required this.selected,
    required this.radius,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final double radius;
  final Widget icon;
  final VoidCallback onTap;

  @override
  State<_TopBarTabPill> createState() => _TopBarTabPillState();
}

class _TopBarTabPillState extends State<_TopBarTabPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
          decoration: BoxDecoration(
            color: widget.selected
                ? AppColors.accent.withValues(alpha: 0.16)
                : _hovered
                ? Colors.white.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(widget.radius),
            border: widget.selected
                ? Border.all(
                    color: AppColors.accent.withValues(alpha: 0.34),
                  )
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              widget.icon,
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: AppText.body.copyWith(
                  color: widget.selected
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                  fontSize: 13.5,
                  fontWeight: widget.selected
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesktopModePickerButton extends StatelessWidget {
  const _DesktopModePickerButton({
    required this.collapsed,
    required this.radius,
    required this.onModeSelected,
    this.compactTopBar = false,
  });

  final bool collapsed;
  final bool compactTopBar;
  final double radius;
  final Future<void> Function(ContentMode mode, StreamKind kind) onModeSelected;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ContentModeCubit, ContentMode>(
      bloc: sl<ContentModeCubit>(),
      builder: (context, mode) {
        final kind = ZModePrefs.streamKind;
        final icon = iconForMode(mode, kind);
        final label = _modeLabel(context, mode, kind);
        return PopupMenuButton<(ContentMode, StreamKind)>(
          tooltip: 'Switch media mode',
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(UiStylePrefs.radius(14)),
            side: const BorderSide(color: AppColors.hairline),
          ),
          onSelected: (picked) => onModeSelected(picked.$1, picked.$2),
          itemBuilder: (ctx) => [
            for (final choice in modeChoices)
              PopupMenuItem(
                value: (choice.mode, choice.kind),
                child: Row(
                  children: [
                    Icon(
                      choice.icon,
                      size: 18,
                      color:
                          (choice.mode == mode &&
                              (mode != ContentMode.anime ||
                                  choice.kind == kind))
                          ? AppColors.accent
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      choice.label(ctx),
                      style: AppText.body.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight:
                            (choice.mode == mode &&
                                (mode != ContentMode.anime ||
                                    choice.kind == kind))
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
          ],
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: collapsed ? 0 : 12,
              vertical: compactTopBar ? 7 : UiStylePrefs.spacing(9),
            ),
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.28),
              ),
            ),
            child: collapsed
                ? Center(
                    child: Icon(icon, size: 20, color: AppColors.accent),
                  )
                : Row(
                    mainAxisSize: compactTopBar
                        ? MainAxisSize.min
                        : MainAxisSize.max,
                    children: [
                      Icon(icon, size: 18, color: AppColors.accent),
                      const SizedBox(width: 8),
                      if (compactTopBar)
                        Text(
                          label,
                          style: AppText.body.copyWith(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body.copyWith(
                              color: AppColors.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.unfold_more_rounded,
                        size: 16,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}
