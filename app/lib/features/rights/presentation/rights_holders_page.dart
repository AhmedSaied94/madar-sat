import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/clock.dart';
import '../../../core/network/swr_snapshot.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/empty_state.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/skeleton.dart';
import '../../../design/components/stale_hint.dart';
import '../../../design/components/top_bar.dart';
import '../../../l10n/app_localizations.dart';
import '../../my_satellites/data/my_satellites_provider.dart';
import '../data/rights_providers.dart';
import '../domain/rights_views.dart';
import 'rights_common.dart';
import 'rights_holder_row.dart';

/// S11.2 and S11.3's second step: the rights holders on one satellite or of one competition,
/// from `GET /v1/rights-holders?satellite_id|competition_id` under `rights:list:<filter>`
/// (FR-061). Each row opens the holder's S11.4.
///
/// The title names the satellite or competition from the lists S11.1 already cached; a deep
/// link with neither cached says «حقوق البث».
class RightsHoldersPage extends ConsumerWidget {
  const RightsHoldersPage({super.key, required this.query});

  final RightsQuery query;

  RightsHoldersProvider get _provider => rightsHoldersProvider(
        satelliteId: query.satelliteId,
        competitionId: query.competitionId,
      );

  String _title(WidgetRef ref, AppLocalizations l) {
    final satelliteId = query.satelliteId;
    final competitionId = query.competitionId;
    if (satelliteId != null) {
      final satellites = ref.watch(satellitesProvider).value?.data ?? const [];
      for (final satellite in satellites) {
        if (satellite.id == satelliteId) return satellite.nameAr;
      }
    } else if (competitionId != null) {
      final competitions = ref.watch(competitionsProvider).value?.data ?? const [];
      for (final competition in competitions) {
        if (competition.id == competitionId) return competition.name;
      }
    }
    return l.s11Title;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final answer = ref.watch(_provider);
    final snapshot = answer.value;
    final holders = snapshot?.data;

    final Widget body;
    if (snapshot != null && holders != null) {
      final age = snapshot.staleAge(Freshness.rights, now: ref.watch(clockProvider)());
      body = RefreshIndicator(
        onRefresh: () => ref.read(_provider.notifier).refresh(),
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
            if (holders.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(title: l.s11NoHolders),
              )
            else
              SliverPadding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  MadarSpace.s4,
                  MadarSpace.s3,
                  MadarSpace.s4,
                  MadarSpace.s6,
                ),
                sliver: SliverList.builder(
                  itemCount: holders.length,
                  itemBuilder: (context, index) => MadarListGroupItem(
                    first: index == 0,
                    last: index == holders.length - 1,
                    child: ListedRightsHolderRow(
                      holder: holders[index],
                      onTap: () => unawaited(context.push('/rights/${holders[index].id}')),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    } else if (answer.hasError) {
      body = RightsFailure(
        error: answer.error,
        onRetry: () => ref.read(_provider.notifier).revalidate(),
      );
    } else {
      body = const Skeleton();
    }

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MadarTopBar.detail(
              title: _title(ref, l),
              onBack: () => context.canPop()
                  ? context.pop()
                  : context.go(RightsQuery(by: query.by).location),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}
