import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/format/bidi.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/badges.dart';
import '../../../design/components/empty_state.dart';
import '../../../design/components/list_row.dart';
import '../../../design/components/search_field.dart';
import '../../../design/components/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../follows/data/follows_repository.dart';
import '../../follows/domain/follow_set.dart';
import '../../system/presentation/system_views.dart';
import '../data/search_providers.dart';
import '../domain/search_results.dart';
import 'commentator_sheet.dart';
import 'search_result_row.dart';

/// S14 Search (`/search`, FR-060, contracts/app-screens.md): the field focused on open, the
/// recent searches while it is empty, and the results grouped فرق · بطولات · قنوات · أقمار ·
/// معلقون with the match highlighted and a shortcut on each row.
///
/// [initialQuery] is the route's `?q=`: it fills the field and is searched at once.
class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key, this.initialQuery});

  final String? initialQuery;

  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery ?? '');

  /// The last answer drawn, so the next query's wait keeps it on screen: the skeleton is
  /// only for the first answer (constitution VIII).
  ({String query, SearchAnswer answer})? _shown;

  SearchQueryProvider get _query => searchQueryProvider(widget.initialQuery);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String text) {
    final query = SearchQuery.sendable(text);
    ref.read(_query.notifier).submit(text);
    if (query.isNotEmpty) unawaited(ref.read(recentSearchListProvider.notifier).add(query));
  }

  void _runRecent(String query) {
    _controller.text = query;
    _submit(query);
  }

  /// A result opened: the query is kept with the recent searches, then the row's screen.
  void _open(String query, SearchKind kind, SearchRow row) {
    unawaited(ref.read(recentSearchListProvider.notifier).add(query));
    switch (kind) {
      case SearchKind.team:
        unawaited(context.push('/team/${row.id}'));
      case SearchKind.competition:
        unawaited(context.push('/competition/${row.id}'));
      case SearchKind.channel:
        unawaited(context.push('/channel/${row.id}'));
      case SearchKind.satellite:
        unawaited(context.push('/satellites/${row.id}'));
      case SearchKind.commentator:
        unawaited(showCommentatorSheet(context, commentatorId: row.id, name: row.name));
    }
  }

  /// The shortcut: follow or unfollow, or for a satellite add it to or take it out of
  /// «أقماري» (research R12). The screen stays.
  void _toggle(SearchKind kind, SearchRow row) {
    final follow = _followKind(kind);
    if (follow != null) {
      unawaited(ref.read(followsRepositoryProvider).toggle(follow, row.id));
      return;
    }
    final next = {...ref.read(settingsProvider).satelliteIds};
    if (!next.remove(row.id)) next.add(row.id);
    unawaited(ref.read(appSettingsProvider.notifier).setSatellites(next));
  }

  static FollowKind? _followKind(SearchKind kind) => switch (kind) {
        SearchKind.team => FollowKind.team,
        SearchKind.competition => FollowKind.competition,
        SearchKind.channel => FollowKind.channel,
        SearchKind.commentator => FollowKind.commentator,
        SearchKind.satellite => null,
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final query = ref.watch(_query);
    // Watched here so the list is read once and stays while results show.
    final recent = ref.watch(recentSearchListProvider).value ?? const <String>[];

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: MadarSpace.s1,
                end: MadarSpace.s4,
                top: MadarSpace.s1,
                bottom: MadarSpace.s1,
              ),
              child: Row(
                children: [
                  IconButton(
                    // `arrow_back` mirrors in RTL and points right (constitution III).
                    icon: Icon(Icons.arrow_back, color: colors.textPrimary),
                    tooltip: l.back,
                    // A deep link to `/search` has nothing under it: back goes home.
                    onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                    constraints: const BoxConstraints(
                      minWidth: MadarLayout.touchMin,
                      minHeight: MadarLayout.touchMin,
                    ),
                  ),
                  const SizedBox(width: MadarSpace.s1),
                  Expanded(
                    child: SearchField(
                      hint: l.s14SearchHint,
                      controller: _controller,
                      autofocus: true,
                      onChanged: ref.read(_query.notifier).type,
                      onSubmitted: _submit,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: query.isEmpty
                  ? _RecentSearches(
                      queries: recent,
                      onRun: _runRecent,
                      onRemove: (query) =>
                          ref.read(recentSearchListProvider.notifier).remove(query),
                      onClear: () => ref.read(recentSearchListProvider.notifier).clear(),
                    )
                  : _results(query),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(String query) {
    final l = AppLocalizations.of(context);
    final answer = ref.watch(searchResultsProvider(query));
    final value = answer.value;
    if (value != null) _shown = (query: query, answer: value);

    if (answer.hasError && value == null) {
      final error = answer.error;
      return SystemFailureView(
        failure: error is ApiFailure ? error : const ApiFailure(),
        onRetry: () => ref.invalidate(searchResultsProvider(query)),
      );
    }
    final shown = _shown;
    if (shown == null) return const Skeleton();
    if (shown.answer.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(title: l.s14NoResults(isolateText(shown.query))),
          ),
        ],
      );
    }
    return _ResultList(
      query: shown.query,
      groups: shown.answer.groups,
      follows: ref.watch(followSetValueProvider),
      mySatellites: ref.watch(settingsProvider).satelliteIds,
      onOpen: (kind, row) => _open(shown.query, kind, row),
      onToggle: _toggle,
    );
  }
}

/// The groups, each a titled `MadarListGroup`, and the board's note on letter variants.
class _ResultList extends StatelessWidget {
  const _ResultList({
    required this.query,
    required this.groups,
    required this.follows,
    required this.mySatellites,
    required this.onOpen,
    required this.onToggle,
  });

  final String query;
  final List<SearchGroup> groups;
  final FollowSet follows;
  final Set<int> mySatellites;
  final void Function(SearchKind kind, SearchRow row) onOpen;
  final void Function(SearchKind kind, SearchRow row) onToggle;

  bool _selected(SearchKind kind, int id) => switch (kind) {
        SearchKind.team => follows.contains(FollowKind.team, id),
        SearchKind.competition => follows.contains(FollowKind.competition, id),
        SearchKind.channel => follows.contains(FollowKind.channel, id),
        SearchKind.commentator => follows.contains(FollowKind.commentator, id),
        SearchKind.satellite => mySatellites.contains(id),
      };

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    return ListView.builder(
      padding: const EdgeInsetsDirectional.only(
        start: MadarSpace.s3,
        end: MadarSpace.s3,
        bottom: MadarSpace.s6,
      ),
      // The groups, then the note.
      itemCount: groups.length + 1,
      itemBuilder: (context, index) {
        if (index == groups.length) return _VariantsNote(text: l.s14VariantsNote);
        final group = groups[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SectionTitle(groupTitle(l, group.kind), color: colors.textTertiary),
            MadarListGroup(
              children: [
                for (final row in group.rows)
                  SearchResultRow(
                    kind: group.kind,
                    row: row,
                    query: query,
                    selected: _selected(group.kind, row.id),
                    onOpen: () => onOpen(group.kind, row),
                    onToggle: () => onToggle(group.kind, row),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }

  /// «فرق», «بطولات», «قنوات», «أقمار», «معلقون».
  static String groupTitle(AppLocalizations l, SearchKind kind) => switch (kind) {
        SearchKind.team => l.s14GroupTeams,
        SearchKind.competition => l.s14GroupCompetitions,
        SearchKind.channel => l.s14GroupChannels,
        SearchKind.satellite => l.s14GroupSatellites,
        SearchKind.commentator => l.s14GroupCommentators,
      };
}

/// The board's `.sec`: a quiet caption above a group.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.color, this.trailing});

  final String text;
  final Color color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(
          start: MadarSpace.s2,
          end: MadarSpace.s1,
          top: MadarSpace.s4,
          bottom: MadarSpace.s2,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: MadarText.textCaption.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
            ?trailing,
          ],
        ),
      );
}

/// «البحث يتجاهل اختلاف الهمزات والتاء المربوطة والألف المقصورة» under the results.
class _VariantsNote extends StatelessWidget {
  const _VariantsNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    final style = MadarText.textCaption.copyWith(color: colors.textTertiary);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: MadarSpace.s4,
        vertical: MadarSpace.s4,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.info_outline, size: MadarText.textCaption.fontSize, color: colors.textTertiary),
          const SizedBox(width: MadarSpace.s2),
          Flexible(child: Text(text, style: style, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// The recent searches, newest first, each removable, with «مسح الكل»; nothing at all
/// when there are none.
class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.queries,
    required this.onRun,
    required this.onRemove,
    required this.onClear,
  });

  final List<String> queries;
  final ValueChanged<String> onRun;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    if (queries.isEmpty) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    return ListView(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s3),
      children: [
        _SectionTitle(
          l.s14RecentTitle,
          color: colors.textTertiary,
          trailing: TextButton(
            onPressed: onClear,
            style: TextButton.styleFrom(foregroundColor: colors.textSecondary),
            child: Text(l.s14ClearRecent),
          ),
        ),
        MadarListGroup(
          children: [
            for (final query in queries)
              MadarListRow(
                icon: Icons.history,
                title: query,
                titleWidget: EntityName(
                  query,
                  style: MadarText.textBody.copyWith(color: colors.textPrimary),
                ),
                onTap: () => onRun(query),
                trailing: Semantics(
                  button: true,
                  label: l.s14RemoveRecent(query),
                  onTap: () => onRemove(query),
                  excludeSemantics: true,
                  child: IconButton(
                    onPressed: () => onRemove(query),
                    icon: Icon(
                      Icons.close,
                      size: MadarText.textBody.fontSize,
                      color: colors.textTertiary,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: MadarLayout.touchMin,
                      minHeight: MadarLayout.touchMin,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
