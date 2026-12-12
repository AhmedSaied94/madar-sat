import 'package:flutter/material.dart';

import '../../../core/config/media_image.dart';
import '../../../core/format/bidi.dart';
import '../../../core/format/digits.dart';
import '../../../core/network/generated/models/rights_holder.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/badges.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/logo.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/rights_views.dart';

/// One rights holder in a list (S8's «حقوق البث», S11.2 and S11.3): a `ListRow` with the
/// holder's logo, its name and one line under it, an optional trailing value, and the
/// chevron when [onTap] opens S11.4. It reads as one node, [semanticLabel] (PB §13.8).
class RightsHolderRow extends StatelessWidget {
  const RightsHolderRow({
    super.key,
    required this.name,
    required this.logo,
    required this.line,
    required this.semanticLabel,
    this.trailing,
    this.onTap,
  });

  final String name;

  /// The API's logo address; [mediaImage] decides whether it may be drawn.
  final String? logo;

  /// What it holds: S8's satellites and count, S11's first competitions. Empty draws none.
  final String line;
  final String semanticLabel;

  /// A value the label already reads (S11's package count), so it adds no node of its own.
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    final trailing = this.trailing;
    return MadarListRow(
      leading: LogoTile(
        kind: LogoTileKind.channel,
        logo: mediaImage(context, logo),
        fallbackText: name,
        size: MadarSpace.s12 - MadarSpace.s2,
      ),
      title: name,
      titleWidget: EntityName(
        name,
        style: MadarText.textBody.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitleWidget: line.isEmpty
          ? null
          : Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: MadarText.textCaption.copyWith(color: colors.textTertiary),
            ),
      semanticLabel: semanticLabel,
      trailing: trailing == null ? null : ExcludeSemantics(child: trailing),
      showChevron: onTap != null,
      onTap: onTap,
    );
  }
}

/// S11's holder row: the first 4 competitions and «+N», and the package count in the
/// Badges count pill (contracts/app-screens.md "Holder row").
class ListedRightsHolderRow extends StatelessWidget {
  const ListedRightsHolderRow({super.key, required this.holder, required this.onTap});

  final RightsHolder holder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final preview = HolderPreview.of(holder);
    final more = preview.more;
    final packages = holder.packageCount > 0 ? l.s11PackageCount(holder.packageCount) : null;
    final line = [
      ...preview.names,
      // «+N» is its own island, so the sign stays before the digits in RTL.
      if (more > 0) isolateText('+${MadarDigits.plain(more)}'),
    ].join(' · ');
    return RightsHolderRow(
      name: holder.name,
      logo: holder.logo,
      line: line,
      semanticLabel: holderLabel(l, preview: preview, name: holder.name, packages: packages),
      trailing: packages == null
          ? null
          : CountBadge(count: holder.packageCount, label: packages),
      onTap: onTap,
    );
  }

  /// «beIN SPORTS، الدوري الإسباني، …، و16 غيرها، 3 باقات»: the name, the competitions shown
  /// and how many more, and the package count, from ARB.
  static String holderLabel(
    AppLocalizations l, {
    required HolderPreview preview,
    required String name,
    required String? packages,
  }) {
    final competitions = [
      ...preview.names,
      if (preview.more > 0) l.s11MoreCount(preview.more),
    ].join(l.listSeparator);
    if (competitions.isNotEmpty && packages != null) {
      return l.s11HolderLabel(name, competitions, packages);
    }
    return [name, if (competitions.isNotEmpty) competitions, ?packages].join(l.listSeparator);
  }
}
