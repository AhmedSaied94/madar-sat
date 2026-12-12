import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/media_image.dart';
import '../../../core/format/bidi.dart';
import '../../../core/format/digits.dart';
import '../../../core/network/generated/models/access.dart';
import '../../../core/network/generated/models/named_ref.dart';
import '../../../core/network/generated/models/rights_holder_detail.dart';
import '../../../core/network/generated/models/rights_holder_frequency.dart';
import '../../../core/theme/madar_line.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/badges.dart';
import '../../../design/components/banner.dart';
import '../../../design/components/form_controls.dart';
import '../../../design/components/frequency_readout.dart';
import '../../../design/components/logo.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/rights_views.dart';

/// S11.4's header: the holder's logo and name, and «20 بطولة · على قمرين», read as one label.
class RightsHolderHeader extends StatelessWidget {
  const RightsHolderHeader({super.key, required this.detail, required this.satellites});

  final RightsHolderDetail detail;

  /// How many satellites its cards are on.
  final int satellites;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final line = [
      l.s8CompetitionsCount(detail.competitionsCount),
      if (satellites > 0) l.s11OnSatellites(satellites),
    ].join(' · ');
    return Semantics(
      container: true,
      header: true,
      label: [detail.name, line].join(l.listSeparator),
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(MadarSpace.s4),
        child: Row(
          children: [
            LogoTile(
              kind: LogoTileKind.channel,
              logo: mediaImage(context, detail.logo),
              fallbackText: detail.name,
              size: MadarSpace.s12 + MadarSpace.s4,
            ),
            const SizedBox(width: MadarSpace.s4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  EntityName(
                    detail.name,
                    style: MadarText.heading1.copyWith(color: colors.textPrimary),
                  ),
                  const SizedBox(height: MadarSpace.s1),
                  Text(
                    line,
                    style: MadarText.textLabel.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// «حقوق البث»'s competitions (up to 29, logo and name), each opening S8, and «+N بطولات»
/// when the holder has more than the server lists.
class RightsHolderCompetitions extends StatelessWidget {
  const RightsHolderCompetitions({super.key, required this.detail});

  /// The most S11.4 lists (PB S11).
  static const int shownMax = 29;

  final RightsHolderDetail detail;

  @override
  Widget build(BuildContext context) {
    final shown = detail.competitions.take(shownMax).toList();
    final more = detail.competitionsCount - shown.length;
    return Wrap(
      spacing: MadarSpace.s2,
      children: [
        for (final competition in shown)
          _CompetitionChip(
            competition: competition,
            onTap: () => unawaited(context.push('/competition/${competition.id}')),
          ),
        if (more > 0) _MoreChip(more: more),
      ],
    );
  }
}

/// A competition chip: the trophy or logo and the name, on `surface-2`, in a 48 dp target.
class _CompetitionChip extends StatelessWidget {
  const _CompetitionChip({required this.competition, required this.onTap});

  final NamedRef competition;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    final logo = mediaImage(context, competition.logo);
    return Semantics(
      button: true,
      label: competition.name,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(MadarRadii.md),
        child: SizedBox(
          height: MadarLayout.touchMin,
          child: Center(
            widthFactor: 1,
            child: Container(
              height: MadarSpace.s8,
              padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s3),
              decoration: BoxDecoration(
                color: colors.surface2,
                borderRadius: BorderRadius.circular(MadarRadii.md),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (logo != null)
                    Image(image: logo, width: MadarSpace.s4, height: MadarSpace.s4)
                  else
                    Icon(
                      Icons.emoji_events_outlined,
                      size: MadarSpace.s4,
                      color: colors.textTertiary,
                    ),
                  const SizedBox(width: MadarSpace.s1),
                  Text(
                    competition.name,
                    style: MadarText.textLabel.copyWith(color: colors.textPrimary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «+15 بطولة»: how many more it holds than S11.4 lists. Nothing to open, so not a button;
/// the number is an LTR island so the sign stays before it.
class _MoreChip extends StatelessWidget {
  const _MoreChip({required this.more});

  final int more;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final style = MadarText.textLabel.copyWith(color: colors.textSecondary);
    return Semantics(
      label: l.s11MoreCount(more),
      excludeSemantics: true,
      child: SizedBox(
        height: MadarLayout.touchMin,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: MadarSpace.s8,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(MadarRadii.md),
              border: Border.all(color: colors.dividerStrong, width: MadarLine.hairline),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                LtrIsland('+${MadarDigits.plain(more)}', style: style),
                const SizedBox(width: MadarSpace.s1),
                Text(l.s11CompetitionsWord(more), style: style),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One «الترددات» card: a carriage on one satellite, its access and package, and its
/// frequencies with the primary first and marked «أساسي».
///
/// The card reads as one Arabic label (channel, satellite, the primary frequency in parts,
/// access, package); each frequency stays its own node that copies it.
class RightsCarriageCard extends StatelessWidget {
  const RightsCarriageCard({super.key, required this.card, required this.channel});

  final CarriageCard card;

  /// The holder's name: the carriage's channel on S11.4.
  final String channel;

  /// «beIN SPORTS، نايل سات، التردد 11054 أفقي 27500، مشفرة، beIN Premium».
  static String label(AppLocalizations l, CarriageCard card, {required String channel}) {
    final primary = card.frequencies.first;
    return [
      l.s11CarriageLabel(
        channel,
        card.satellite.nameAr,
        MadarDigits.plain(primary.mhz),
        FrequencyReadout.polarizationWord(l, primary.pol),
        MadarDigits.plain(primary.sr),
        card.access == Access.free ? l.free : l.encrypted,
      ),
      ?card.package,
    ].join(l.listSeparator);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label(l, card, channel: channel),
      child: Container(
        padding: const EdgeInsetsDirectional.all(MadarSpace.s3),
        decoration: BoxDecoration(
          color: colors.surface1,
          borderRadius: BorderRadius.circular(MadarRadii.xl),
          border: Border.all(color: colors.divider, width: MadarLine.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ExcludeSemantics(child: _CardHeading(card: card)),
            for (final (index, frequency) in card.frequencies.indexed) ...[
              if (index != 0)
                Divider(
                  height: MadarLine.hairline,
                  thickness: MadarLine.hairline,
                  color: colors.divider,
                ),
              _FrequencyLine(frequency: frequency),
            ],
          ],
        ),
      ),
    );
  }
}

/// The satellite's Arabic and Latin names, then the access badge with the package.
class _CardHeading extends StatelessWidget {
  const _CardHeading({required this.card});

  final CarriageCard card;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: MadarSpace.s1),
      child: Row(
        children: [
          Icon(Icons.satellite_alt_outlined, size: MadarSpace.s4, color: colors.textSecondary),
          const SizedBox(width: MadarSpace.s2),
          Text(
            card.satellite.nameAr,
            style: MadarText.textStrong.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(width: MadarSpace.s2),
          Flexible(
            child: LtrIsland(
              card.satellite.nameEn,
              style: MadarText.textCaption.copyWith(color: colors.textTertiary),
            ),
          ),
          const Spacer(),
          AccessBadge(access: card.access, provider: card.package),
        ],
      ),
    );
  }
}

/// One frequency: the primary's mark, the dark readout, «أساسي», and the copy button. It
/// reads as «التردد 11054، أفقي، معدل الترميز 27500، أساسي» and copies when activated.
class _FrequencyLine extends StatelessWidget {
  const _FrequencyLine({required this.frequency});

  final RightsHolderFrequency frequency;

  Future<void> _copy(BuildContext context) async {
    final message = AppLocalizations.of(context).copiedFrequency;
    await Clipboard.setData(
      ClipboardData(
        text: [
          MadarDigits.plain(frequency.mhz),
          frequency.pol.json ?? '',
          MadarDigits.plain(frequency.sr),
        ].join(' '),
      ),
    );
    if (!context.mounted) return;
    MadarSnackbar.show(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final primary = frequency.isPrimary;
    void copy() => unawaited(_copy(context));
    final spoken = [
      '${l.frequency} ${MadarDigits.plain(frequency.mhz)}',
      FrequencyReadout.polarizationWord(l, frequency.pol),
      '${l.symbolRate} ${MadarDigits.plain(frequency.sr)}',
      if (primary) l.s11Primary,
    ].join(l.listSeparator);
    return Semantics(
      container: true,
      button: true,
      label: spoken,
      onTap: copy,
      excludeSemantics: true,
      child: Row(
        children: [
          MadarRadio(selected: primary, onTap: null, label: l.s11Primary),
          FrequencyReadout(
            mhz: frequency.mhz,
            polarization: frequency.pol,
            symbolRate: frequency.sr,
            onTap: copy,
          ),
          const Spacer(),
          if (primary)
            Text(
              l.s11Primary,
              style: MadarText.textMicro.copyWith(color: colors.accentText),
            ),
          IconButton(
            icon: Icon(Icons.copy_outlined, size: MadarSpace.s4, color: colors.textTertiary),
            tooltip: l.copyFrequency,
            onPressed: copy,
            constraints: const BoxConstraints(
              minWidth: MadarLayout.touchMin,
              minHeight: MadarLayout.touchMin,
            ),
          ),
        ],
      ),
    );
  }
}
