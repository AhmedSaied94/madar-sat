import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/generated/models/competition_detail.dart';
import '../../../core/network/generated/models/rights_holder_ref.dart';
import '../../../core/network/generated/models/satellite_ref.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/button.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/logo.dart';
import '../../../l10n/app_localizations.dart';
import '../../rights/presentation/rights_holder_row.dart';

/// S8's header: the competition's logo and name, then the follow toggle and the shortcut that
/// scrolls to the rights section (§S8).
///
/// No hide/show: that arrives with S15's competition controls on D8. The logo and name read as
/// one Arabic label, and each button stays outside it as its own node.
class CompetitionHeader extends StatelessWidget {
  const CompetitionHeader({
    super.key,
    required this.detail,
    required this.logo,
    required this.following,
    required this.onFollow,
    required this.showRightsShortcut,
    required this.onOpenRights,
  });

  final CompetitionDetail detail;
  final ImageProvider? logo;
  final bool following;
  final VoidCallback onFollow;

  /// True when the competition has rights holders to scroll to.
  final bool showRightsShortcut;
  final VoidCallback onOpenRights;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        MadarSpace.s4,
        MadarSpace.s4,
        MadarSpace.s4,
        MadarSpace.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: detail.name,
            excludeSemantics: true,
            child: Row(
              children: [
                LogoTile(
                  kind: LogoTileKind.competition,
                  logo: logo,
                  fallbackText: detail.name,
                  size: MadarSpace.s12 + MadarSpace.s6,
                ),
                const SizedBox(width: MadarSpace.s4),
                Expanded(
                  child: Text(
                    detail.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: MadarText.heading1.copyWith(color: colors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: MadarSpace.s4),
          Row(
            children: [
              Expanded(
                child: MadarButton(
                  label: following ? l.s8FollowingCompetition : l.s8FollowCompetition,
                  icon: following ? Icons.star : Icons.star_border,
                  variant: following ? MadarButtonVariant.secondary : MadarButtonVariant.outline,
                  expanded: true,
                  onPressed: onFollow,
                ),
              ),
              if (showRightsShortcut) ...[
                const SizedBox(width: MadarSpace.s2),
                MadarButton(
                  label: l.s8Rights,
                  icon: Icons.verified_outlined,
                  variant: MadarButtonVariant.secondary,
                  onPressed: onOpenRights,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// «حقوق البث»: who carries the competition and on which satellites. Each row opens the
/// holder's S11.4 (§S8, D7).
class RightsHoldersSection extends StatelessWidget {
  const RightsHoldersSection({super.key, required this.holders});

  final List<RightsHolderRef> holders;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    if (holders.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            MadarSpace.s5,
            MadarSpace.s6,
            MadarSpace.s5,
            MadarSpace.s2,
          ),
          child: Row(
            children: [
              Text(
                l.s8Rights,
                style: MadarText.textLabel.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: MadarSpace.s2),
              Text(
                l.s8RightsCount(holders.length),
                style: MadarText.textCaption.copyWith(color: colors.textTertiary),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s4),
          child: MadarListGroup(
            children: [for (final holder in holders) _HolderRow(holder: holder)],
          ),
        ),
      ],
    );
  }
}

/// One S8 holder: its logo, its name and «هوت بيرد · 9 بطولات»; it opens S11.4 (D7).
class _HolderRow extends StatelessWidget {
  const _HolderRow({required this.holder});

  final RightsHolderRef holder;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final satellites = [
      for (final SatelliteRef satellite in holder.satellites) satellite.nameAr,
    ].join(l.listSeparator);
    final competitions = l.s8CompetitionsCount(holder.competitionCount);
    final line = satellites.isEmpty ? competitions : l.s8RightsLine(satellites, competitions);
    return RightsHolderRow(
      name: holder.name,
      logo: holder.logo,
      line: line,
      semanticLabel: [holder.name, line].join(l.listSeparator),
      onTap: () => context.push('/rights/${holder.id}'),
    );
  }
}
