import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/media_image.dart';
import '../../../core/format/bidi.dart';
import '../../../core/format/clock.dart';
import '../../../core/network/generated/models/competition.dart';
import '../../../core/network/generated/models/satellite.dart';
import '../../../core/network/swr_snapshot.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/empty_state.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/logo.dart';
import '../../../design/components/search_field.dart';
import '../../../design/components/skeleton.dart';
import '../../../design/components/stale_hint.dart';
import '../../../l10n/app_localizations.dart';
import '../../frequencies/domain/satellite_filter.dart';
import '../../my_satellites/data/my_satellites_provider.dart';
import '../data/rights_providers.dart';
import '../domain/rights_views.dart';
import 'rights_common.dart';

/// S11.2: the satellites from the cached `/v1/satellites`, «أقماري» first, each opening the
/// holders on it.
class SatelliteChoices extends ConsumerWidget {
  const SatelliteChoices({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final answer = ref.watch(satellitesProvider);
    final snapshot = answer.value;
    final satellites = snapshot?.data;
    if (snapshot == null || satellites == null) {
      return answer.hasError
          ? RightsFailure(
              error: answer.error,
              onRetry: () => ref.read(satellitesProvider.notifier).revalidate(),
            )
          : const Skeleton();
    }
    final mine = ref.watch(mySatelliteIdsProvider);
    final groups = partitionSatellites(satellites, isMine: (s) => mine.contains(s.id));
    final entries = <_Entry>[
      if (groups.mine.isNotEmpty) ...[
        _Heading(l.navSatellites),
        ..._rows(groups.mine),
      ],
      if (groups.others.isNotEmpty) ...[
        if (groups.mine.isNotEmpty) _Heading(l.s5SectionAll),
        ..._rows(groups.others),
      ],
    ];
    return _ChoiceList(
      snapshot: snapshot,
      freshness: Freshness.satellites,
      onRefresh: () => ref.read(satellitesProvider.notifier).refresh(),
      empty: EmptyState(title: l.s5NoSatellitesTitle, body: l.s5NoSatellitesBody),
      itemCount: entries.length,
      itemBuilder: (context, index) => switch (entries[index]) {
        _Heading(:final title) => RightsSectionHeading(title: title),
        _SatelliteRow(:final satellite, :final first, :final last) => MadarListGroupItem(
            first: first,
            last: last,
            child: _SatelliteChoice(satellite: satellite),
          ),
      },
    );
  }

  static Iterable<_Entry> _rows(List<Satellite> satellites) sync* {
    for (final (index, satellite) in satellites.indexed) {
      yield _SatelliteRow(
        satellite,
        first: index == 0,
        last: index == satellites.length - 1,
      );
    }
  }
}

sealed class _Entry {
  const _Entry();
}

class _Heading extends _Entry {
  const _Heading(this.title);

  final String title;
}

class _SatelliteRow extends _Entry {
  const _SatelliteRow(this.satellite, {required this.first, required this.last});

  final Satellite satellite;
  final bool first;
  final bool last;
}

/// One satellite: its tile, Arabic name and Latin name; it opens the holders on it.
class _SatelliteChoice extends StatelessWidget {
  const _SatelliteChoice({required this.satellite});

  final Satellite satellite;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    return MadarListRow(
      leading: LogoTile(
        kind: LogoTileKind.satellite,
        logo: mediaImage(context, satellite.logo),
        fallbackText: satellite.nameAr,
        size: MadarSpace.s12 - MadarSpace.s2,
      ),
      title: satellite.nameAr,
      subtitleWidget: LtrIsland(
        satellite.nameEn,
        style: MadarText.textCaption.copyWith(color: colors.textTertiary),
      ),
      semanticLabel: [satellite.nameAr, satellite.nameEn].join(l.listSeparator),
      showChevron: true,
      onTap: () => unawaited(context.push(RightsQuery.satellite(satellite.id).location)),
    );
  }
}

/// S11.3: the competitions from the cached `/v1/competitions`, searched on the device with
/// S5's folding, each opening its holders. The field's text is the only state, and no key
/// sends a request.
class CompetitionChoices extends ConsumerStatefulWidget {
  const CompetitionChoices({super.key});

  @override
  ConsumerState<CompetitionChoices> createState() => _CompetitionChoicesState();
}

class _CompetitionChoicesState extends ConsumerState<CompetitionChoices> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            MadarSpace.s4,
            MadarSpace.s3,
            MadarSpace.s4,
            0,
          ),
          child: SearchField(hint: l.s11SearchCompetition, controller: _search, dense: true),
        ),
        Expanded(
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _search,
            builder: (context, value, _) => _CompetitionList(query: value.text),
          ),
        ),
      ],
    );
  }
}

class _CompetitionList extends ConsumerWidget {
  const _CompetitionList({required this.query});

  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final answer = ref.watch(competitionsProvider);
    final snapshot = answer.value;
    final all = snapshot?.data;
    if (snapshot == null || all == null) {
      return answer.hasError
          ? RightsFailure(
              error: answer.error,
              onRetry: () => ref.read(competitionsProvider.notifier).revalidate(),
            )
          : const Skeleton();
    }
    final shown = filterCompetitions(all, query);
    return _ChoiceList(
      snapshot: snapshot,
      freshness: Freshness.rights,
      onRefresh: () => ref.read(competitionsProvider.notifier).refresh(),
      empty: EmptyState(title: l.s11NoCompetitions),
      itemCount: shown.length,
      itemBuilder: (context, index) => MadarListGroupItem(
        first: index == 0,
        last: index == shown.length - 1,
        child: _CompetitionChoice(competition: shown[index]),
      ),
    );
  }
}

class _CompetitionChoice extends StatelessWidget {
  const _CompetitionChoice({required this.competition});

  final Competition competition;

  @override
  Widget build(BuildContext context) => MadarListRow(
        leading: LogoTile(
          kind: LogoTileKind.competition,
          logo: mediaImage(context, competition.logo),
          fallbackText: competition.name,
          size: MadarSpace.s12 - MadarSpace.s2,
        ),
        title: competition.name,
        semanticLabel: competition.name,
        showChevron: true,
        onTap: () => unawaited(context.push(RightsQuery.competition(competition.id).location)),
      );
}

/// A pull-to-refresh list with the copy's age when it is past [freshness], built lazily,
/// or [empty] when there is nothing to list.
class _ChoiceList extends ConsumerWidget {
  const _ChoiceList({
    required this.snapshot,
    required this.freshness,
    required this.onRefresh,
    required this.empty,
    required this.itemCount,
    required this.itemBuilder,
  });

  final SwrSnapshot<Object?> snapshot;
  final Duration freshness;
  final Future<void> Function() onRefresh;
  final Widget empty;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final age = snapshot.staleAge(freshness, now: ref.watch(clockProvider)());
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (age != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  MadarSpace.s4,
                  MadarSpace.s2,
                  MadarSpace.s4,
                  0,
                ),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: StaleHint(age: age),
                ),
              ),
            ),
          if (itemCount == 0)
            SliverFillRemaining(hasScrollBody: false, child: empty)
          else
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                MadarSpace.s4,
                MadarSpace.s3,
                MadarSpace.s4,
                MadarSpace.s6,
              ),
              sliver: SliverList.builder(itemCount: itemCount, itemBuilder: itemBuilder),
            ),
        ],
      ),
    );
  }
}
