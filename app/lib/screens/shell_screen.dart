import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n.dart';
import '../core/theme.dart';
import 'education_screen.dart';
import 'home_screen.dart';
import 'scan_screen.dart';
import 'settings_screen.dart';

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  final PageController _controller = PageController();
  int _index = 0;

  static const _items = [
    _NavData(
      icon: Icons.home_rounded,
      activeIcon: Icons.home_rounded,
      labelKey: 'navHome',
    ),
    _NavData(
      icon: Icons.center_focus_strong_outlined,
      activeIcon: Icons.center_focus_strong_rounded,
      labelKey: 'navScan',
    ),
    _NavData(
      icon: Icons.menu_book_outlined,
      activeIcon: Icons.menu_book_rounded,
      labelKey: 'navEducation',
    ),
    _NavData(
      icon: Icons.tune_rounded,
      activeIcon: Icons.tune_rounded,
      labelKey: 'navSettings',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _controller.jumpToPage(index);
    } else {
      _controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutQuart,
      );
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 40;
    return Scaffold(
      extendBody: true,
      body: PageView(
        controller: _controller,
        physics: const NeverScrollableScrollPhysics(),
        onPageChanged: (index) => setState(() => _index = index),
        children: [
          HomeScreen(onScan: () => _goTo(1), onOpenSettings: () => _goTo(3)),
          const ScanScreen(),
          const EducationScreen(),
          const SettingsScreen(),
        ],
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : _LiquidNavBar(selected: _index, items: _items, onSelected: _goTo),
    );
  }
}

class _NavData {
  const _NavData({
    required this.icon,
    required this.activeIcon,
    required this.labelKey,
  });

  final IconData icon;
  final IconData activeIcon;
  final String labelKey;
}

class _LiquidNavBar extends StatelessWidget {
  const _LiquidNavBar({
    required this.selected,
    required this.items,
    required this.onSelected,
  });

  final int selected;
  final List<_NavData> items;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final l = L10n.of(context);
    final reduced = AppMotion.reduced(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 380);
    final leftIndices = [for (var i = 0; i < selected; i++) i];
    final rightIndices = [for (var i = selected + 1; i < items.length; i++) i];

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: SizedBox(
        height: 62,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leftIndices.isNotEmpty) ...[
              _NavPillGroup(
                duration: duration,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final i in leftIndices)
                      _LiquidNavItem(
                        data: items[i],
                        label: l.t(items[i].labelKey),
                        selected: false,
                        duration: duration,
                        onTap: () => onSelected(i),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
            ],
            _NavPillGroup(
              duration: duration,
              isActive: true,
              child: _LiquidNavItem(
                data: items[selected],
                label: l.t(items[selected].labelKey),
                selected: true,
                duration: duration,
                onTap: () => onSelected(selected),
              ),
            ),
            if (rightIndices.isNotEmpty) ...[
              const SizedBox(width: 10),
              _NavPillGroup(
                duration: duration,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final i in rightIndices)
                      _LiquidNavItem(
                        data: items[i],
                        label: l.t(items[i].labelKey),
                        selected: false,
                        duration: duration,
                        onTap: () => onSelected(i),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NavPillGroup extends StatelessWidget {
  const _NavPillGroup({
    required this.duration,
    required this.child,
    this.isActive = false,
  });

  final Duration duration;
  final Widget child;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final pillColor = isDark
        ? (isActive ? scheme.primary : const Color(0xFF161B22))
        : const Color(0xFF0B0D12);

    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      height: 56,
      padding: EdgeInsets.symmetric(horizontal: isActive ? 8 : 6),
      decoration: BoxDecoration(
        color: pillColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: isActive ? 0.16 : 0.08)
              : Colors.black.withValues(alpha: 0.08),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.16),
            blurRadius: isActive ? 20 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

class _LiquidNavItem extends StatelessWidget {
  const _LiquidNavItem({
    required this.data,
    required this.label,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final _NavData data;
  final String label;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final fgColor = isDark && selected ? scheme.onPrimary : Colors.white;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        splashColor: fgColor.withValues(alpha: 0.14),
        highlightColor: fgColor.withValues(alpha: 0.08),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 46, minHeight: 46),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: selected ? 12 : 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  duration: duration,
                  curve: AppMotion.spring,
                  scale: selected ? 1.08 : 1.0,
                  child: Icon(
                    selected ? data.activeIcon : data.icon,
                    size: 22,
                    color: selected
                        ? fgColor
                        : fgColor.withValues(alpha: 0.85),
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: duration,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: Text(
                      label,
                      key: ValueKey(label),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: fgColor,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.1,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
