import 'package:flutter/material.dart';

import '../../core/format/digits.dart';
import '../../core/theme/madar_line.dart';
import '../../core/theme/madar_tokens.dart';
import '../../l10n/app_localizations.dart';
import 'status_block.dart' show LiveDot;

class FilterChipItem<T> {
  const FilterChipItem({
    required this.value,
    required this.label,
    this.count,
    this.isLive = false,
  });

  final T value;
  final String label;

  /// Shown dimmed and tabular after the label; a count of zero is not drawn.
  final int? count;

  /// The live chip carries the pulsing `live` dot, the only chip allowed a status colour.
  final bool isLive;
}

/// Filter chips for the match list: single select, one row that scrolls sideways and never
/// wraps (Chip README). The selected chip is inverted.
class FilterChipRow<T> extends StatelessWidget {
  const FilterChipRow({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
  });

  final List<FilterChipItem<T>> items;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: MadarSpace.s4,
        vertical: MadarSpace.s1,
      ),
      child: Row(
        children: [
          for (final item in items) ...[
            if (item != items.first) const SizedBox(width: MadarSpace.s2),
            MadarChip(
              label: item.label,
              count: item.count,
              isLive: item.isLive,
              selected: item.value == selected,
              onTap: () => onSelected(item.value),
            ),
          ],
        ],
      ),
    );
  }
}

/// One chip of the Chip family (Chip README): `FilterChipRow`'s and `SportSwitcher`'s.
///
/// States: default, hover and pressed (the ink), selected (inverted: `text-primary` fill,
/// `text-on-inverse` label), focus (the `focus-ring` outline, for a keyboard on the web) and
/// disabled (no [onTap]: `text-disabled`, no ink). The count is tabular and dimmed, and a
/// count of zero is not drawn. The chip reads as one label, «label، count», and says
/// whether it is selected; [semanticLabel] replaces that label when a screen needs more
/// words (S13's «كرة القدم، 85 مباراة»).
class MadarChip extends StatefulWidget {
  const MadarChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.isLive = false,
    this.count,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final int? count;
  final bool isLive;
  final bool selected;

  /// Null draws the disabled chip.
  final VoidCallback? onTap;

  /// A glyph before the label (S13's sport icons); never an emoji (constitution IV).
  final IconData? icon;
  final String? semanticLabel;

  @override
  State<MadarChip> createState() => _MadarChipState();
}

class _MadarChipState extends State<MadarChip> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final label = widget.label;
    final selected = widget.selected;
    final enabled = widget.onTap != null;
    final shownCount = (widget.count ?? 0) > 0 ? widget.count : null;
    final semantic = widget.semanticLabel ??
        (shownCount == null ? label : '$label${l.listSeparator}${MadarDigits.plain(shownCount)}');
    final foreground = !enabled
        ? colors.textDisabled
        : selected
            ? colors.textOnInverse
            : colors.textSecondary;
    final Border? border;
    if (_focused) {
      border = Border.all(color: colors.focusRing, width: MadarLine.hairline * 2);
    } else if (selected) {
      border = null;
    } else {
      border = Border.all(color: colors.dividerStrong, width: MadarLine.hairline);
    }
    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      selected: selected,
      label: semantic,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (focused) => setState(() => _focused = focused),
          borderRadius: BorderRadius.circular(MadarRadii.pill),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: MadarLayout.touchMin),
            child: Center(
              child: Container(
                height: MadarSpace.s8 + MadarSpace.s1,
                padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s3),
                decoration: BoxDecoration(
                  color: selected && enabled ? colors.textPrimary : null,
                  borderRadius: BorderRadius.circular(MadarRadii.pill),
                  border: border,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isLive) ...[
                      const LiveDot(),
                      const SizedBox(width: MadarSpace.s1),
                    ],
                    if (widget.icon != null) ...[
                      Icon(widget.icon, size: MadarText.textBody.fontSize, color: foreground),
                      const SizedBox(width: MadarSpace.s1),
                    ],
                    Text(
                      label,
                      maxLines: 1,
                      style: MadarText.textLabel.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (shownCount != null) ...[
                      const SizedBox(width: MadarSpace.s1),
                      _Count(count: shownCount, selected: selected && enabled),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.count, required this.selected});

  final int count;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    return Container(
      constraints: const BoxConstraints(minWidth: MadarSpace.s5),
      height: MadarSpace.s5,
      alignment: Alignment.center,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s1),
      decoration: BoxDecoration(
        color: selected ? colors.textOnInverse.withValues(alpha: 0.22) : colors.surface3,
        borderRadius: BorderRadius.circular(MadarRadii.pill),
      ),
      child: Text(
        MadarDigits.plain(count),
        style: MadarText.textMicro.copyWith(
          color: selected ? colors.textOnInverse : colors.textPrimary,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
