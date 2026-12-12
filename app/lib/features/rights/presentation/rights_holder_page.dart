import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/clock.dart';
import '../../../core/network/generated/models/rights_holder_detail.dart';
import '../../../core/network/swr_snapshot.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/skeleton.dart';
import '../../../design/components/stale_hint.dart';
import '../../../design/components/top_bar.dart';
import '../../../l10n/app_localizations.dart';
import '../data/rights_providers.dart';
import '../domain/rights_views.dart';
import 'rights_common.dart';
import 'rights_holder_sections.dart';

/// S11.4 Rights holder (`/rights/:id`, FR-061): the header, «حقوق البث» with the
/// competitions it holds (each opening S8), and «الترددات» with a card per carriage per
/// satellite, primary frequency first.
///
/// It reads `GET /v1/rights-holders/{id}` stale-while-revalidate under `rights:<id>`, shows
/// the copy's age past 24 h, and pull to refresh waits for the server.
class RightsHolderPage extends ConsumerWidget {
  const RightsHolderPage({super.key, required this.rightsHolderId});

  final int rightsHolderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final provider = rightsHolderDetailProvider(rightsHolderId);
    final answer = ref.watch(provider);
    final snapshot = answer.value;
    final detail = snapshot?.data;

    final Widget body;
    if (snapshot != null && detail != null) {
      body = RefreshIndicator(
        onRefresh: () => ref.read(provider.notifier).refresh(),
        child: _Loaded(
          detail: detail,
          age: snapshot.staleAge(Freshness.rights, now: ref.watch(clockProvider)()),
        ),
      );
    } else if (answer.hasError) {
      body = RightsFailure(
        error: answer.error,
        onRetry: () => ref.read(provider.notifier).revalidate(),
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
            // The header names the holder once it is here (the board's bar has no title).
            MadarTopBar.detail(
              title: detail == null ? l.s11Title : null,
              onBack: () => context.canPop() ? context.pop() : context.go('/rights'),
            ),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.detail, required this.age});

  final RightsHolderDetail detail;
  final Duration? age;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cards = carriageCards(detail);
    final age = this.age;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: RightsHolderHeader(detail: detail, satellites: satelliteCount(cards)),
        ),
        if (age != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s4),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: StaleHint(age: age),
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s4),
          sliver: SliverMainAxisGroup(
            slivers: [
              if (detail.competitions.isNotEmpty) ...[
                SliverToBoxAdapter(
                  child: RightsSectionHeading(
                    title: l.s11Title,
                    count: detail.competitionsCount,
                  ),
                ),
                SliverToBoxAdapter(child: RightsHolderCompetitions(detail: detail)),
              ],
              if (cards.isNotEmpty) ...[
                SliverToBoxAdapter(child: RightsSectionHeading(title: l.s11Frequencies)),
                SliverList.separated(
                  itemCount: cards.length,
                  itemBuilder: (context, index) =>
                      RightsCarriageCard(card: cards[index], channel: detail.name),
                  separatorBuilder: (context, index) => const SizedBox(height: MadarSpace.s2),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: MadarSpace.s6)),
            ],
          ),
        ),
      ],
    );
  }
}
