import 'package:flutter/material.dart';

import '../../../core/config/media_image.dart';
import '../../../core/format/bidi.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/button.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/logo.dart';
import '../../../l10n/app_localizations.dart';
import '../../frequencies/domain/search_normalize.dart';
import '../domain/search_results.dart';

/// The size of a result's logo or crest: the board's `t40` / `l40`.
const double _logoSize = MadarSpace.s5 * 2;

/// One S14 result: logo or crest, the name with the matched part highlighted, the subtitle,
/// and the shortcut (contracts/app-screens.md).
///
/// The row reads as one Arabic label («فريق، الأهلي، الدوري المصري الممتاز، تتابعه»), and
/// the shortcut keeps its own («متابعة الأهلي»), so both are reachable (PB §13.8).
class SearchResultRow extends StatelessWidget {
  const SearchResultRow({
    super.key,
    required this.kind,
    required this.row,
    required this.query,
    required this.selected,
    required this.onOpen,
    required this.onToggle,
  });

  final SearchKind kind;
  final SearchRow row;

  /// What was searched: the part of [SearchRow.name] it matches is highlighted.
  final String query;

  /// Followed, or for a satellite in «أقماري».
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final subtitle = row.subtitle;
    final isSatellite = kind == SearchKind.satellite;
    final label = [
      kindLabel(l, kind),
      row.name,
      ?subtitle,
      if (selected) isSatellite ? l.s14InMySatellites : l.s14Followed,
    ].join(l.listSeparator);

    return MadarListRow(
      title: row.name,
      semanticLabel: label,
      leading: _leading(context),
      titleWidget: HighlightedName(
        row.name,
        query: query,
        style: MadarText.textBody.copyWith(
          color: colors.textPrimary,
          fontWeight: FontWeight.w500,
        ),
      ),
      subtitleWidget: subtitle == null
          ? null
          : _Subtitle(
              subtitle,
              style: MadarText.textCaption.copyWith(color: colors.textTertiary),
            ),
      onTap: onOpen,
      trailing: isSatellite
          ? FollowButton(
              compact: true,
              following: selected,
              onPressed: onToggle,
              icon: Icons.satellite_alt_outlined,
              followingIcon: Icons.satellite_alt,
              label: l.s14AddToMineAction(row.name),
              followingLabel: l.s14RemoveFromMineAction(row.name),
            )
          : FollowButton(
              compact: true,
              following: selected,
              onPressed: onToggle,
              label: l.s14FollowAction(row.name),
              followingLabel: l.s14UnfollowAction(row.name),
            ),
    );
  }

  Widget _leading(BuildContext context) {
    final logo = mediaImage(context, row.logo);
    return switch (kind) {
      SearchKind.team => TeamCrest(name: row.name, logo: logo, size: _logoSize),
      SearchKind.competition => LogoTile(
          kind: LogoTileKind.competition,
          logo: logo,
          fallbackText: row.name,
          size: _logoSize,
        ),
      SearchKind.channel => LogoTile(
          kind: LogoTileKind.channel,
          logo: logo,
          fallbackText: row.name,
          size: _logoSize,
        ),
      SearchKind.satellite => LogoTile(
          kind: LogoTileKind.satellite,
          logo: logo,
          fallbackText: row.name,
          size: _logoSize,
        ),
      SearchKind.commentator => LogoTile(
          kind: LogoTileKind.commentator,
          logo: logo,
          fallbackText: row.name,
          size: _logoSize,
        ),
    };
  }

  /// «فريق», «بطولة», «قناة», «قمر», «معلّق»: what a screen reader says first.
  static String kindLabel(AppLocalizations l, SearchKind kind) => switch (kind) {
        SearchKind.team => l.s14KindTeam,
        SearchKind.competition => l.s14KindCompetition,
        SearchKind.channel => l.s14KindChannel,
        SearchKind.satellite => l.s14KindSatellite,
        SearchKind.commentator => l.s14KindCommentator,
      };
}

/// A name with the parts that match [query] highlighted, mapped back to the characters as
/// written («الاهلي» marks «الأهلي», tashkeel and all). A Latin name is an LTR island
/// (constitution III).
class HighlightedName extends StatelessWidget {
  const HighlightedName(this.text, {super.key, required this.query, required this.style});

  final String text;
  final String query;
  final TextStyle style;

  static final RegExp _arabic = RegExp(r'[؀-ۿ]');

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    final marked = style.copyWith(backgroundColor: colors.accentContainer);
    final spans = <TextSpan>[];
    var at = 0;
    for (final range in highlightRanges(text, query)) {
      if (range.start > at) spans.add(TextSpan(text: text.substring(at, range.start)));
      spans.add(TextSpan(text: text.substring(range.start, range.end), style: marked));
      at = range.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    final rich = Text.rich(
      TextSpan(style: style, children: spans),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    if (_arabic.hasMatch(text)) return rich;
    return Directionality(textDirection: TextDirection.ltr, child: rich);
  }
}

/// A subtitle: Arabic as it is, a Latin satellite name («Nilesat 7.0W») as an LTR island.
class _Subtitle extends StatelessWidget {
  const _Subtitle(this.text, {required this.style});

  final String text;
  final TextStyle style;

  static final RegExp _arabic = RegExp(r'[؀-ۿ]');

  @override
  Widget build(BuildContext context) => _arabic.hasMatch(text)
      ? Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis)
      : LtrIsland(text, style: style);
}
