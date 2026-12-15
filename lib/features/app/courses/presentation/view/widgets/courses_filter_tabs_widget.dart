import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:google_fonts/google_fonts.dart';
import 'package:roboo/core/utils/colors.dart';
import 'package:roboo/core/utils/app_localizations.dart';
import 'package:roboo/core/widgets/filter_chip_icon.dart';

class CourseFilterTabs extends StatefulWidget {
  final int selectedIndex;
  final Function(int) onSelect;
  final List<Map<String, dynamic>> filters;
  final ScrollPhysics? physics;
  final Clip clipBehavior;

  const CourseFilterTabs({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.filters,
    this.physics,
    this.clipBehavior = Clip.hardEdge,
  });

  @override
  State<CourseFilterTabs> createState() => _CourseFilterTabsState();
}

class _CourseFilterTabsState extends State<CourseFilterTabs> {
  /// One key per chip, so the selected one can be scrolled into view without
  /// knowing its width — the labels are translated and vary in length.
  final Map<int, GlobalKey> _chipKeys = {};

  GlobalKey _keyFor(int index) => _chipKeys.putIfAbsent(index, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _revealSelected();
  }

  @override
  void didUpdateWidget(covariant CourseFilterTabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A selection made elsewhere — the home screen's category shapes — lands
    // here as a new index; the row scrolls so the chip is on screen and not
    // sitting off the right edge while looking unselected.
    if (oldWidget.selectedIndex != widget.selectedIndex ||
        oldWidget.filters.length != widget.filters.length) {
      _revealSelected();
    }
  }

  void _revealSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipContext = _keyFor(widget.selectedIndex).currentContext;
      if (chipContext == null) return;

      Scrollable.ensureVisible(
        chipContext,
        // Centred, so the neighbours on both sides stay visible too.
        alignment: 0.5,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentLocale = Localizations.localeOf(context).languageCode;
    final selectedIndex = widget.selectedIndex;
    final filters = widget.filters;
    final onSelect = widget.onSelect;

    return SizedBox(
      height: 60,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        key: ValueKey(currentLocale),
        physics: widget.physics,
        clipBehavior: widget.clipBehavior,
        scrollDirection: Axis.horizontal,
        // Builds every chip up front, so a chip far off the right edge has a
        // context to scroll to. A handful of topics makes this free.
        scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
        itemCount: filters.length,
        separatorBuilder: (c, i) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final bool isSelected = index == selectedIndex;
          const Color themeColor = AppColors.primaryColors;
          final filter = filters[index];
          final icon = filter['icon'];
          final label = filter['label']?.toString() ?? '';
          final shouldTranslate = filter['translateLabel'] as bool? ?? true;

          return Padding(
            key: _keyFor(index),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: GestureDetector(
              onTap: () => onSelect(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isSelected ? themeColor : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primaryTwoColors
                        : AppColors.secColors,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isSelected
                          ? AppColors.primaryTwoColors
                          : themeColor.withValues(alpha: 0.7),
                      blurRadius: isSelected ? 0 : 4,
                      spreadRadius: 0,
                      offset: Offset(0, (isSelected ? 3 : 0)),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon is String && icon.isNotEmpty) ...[
                      FilterChipIcon(source: icon),
                      const SizedBox(width: 12),
                    ],
                    Text(
                      shouldTranslate ? label.tr(context) : label,
                      style: GoogleFonts.cairo(
                        color: isSelected ? Colors.white : themeColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        height: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
