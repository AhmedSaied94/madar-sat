/// What `GET /v1/search` finds, as S14 shows it (FR-060, contracts/app-screens.md).
library;

/// The five kinds S14 groups, in the board's order: فرق · بطولات · قنوات · أقمار · معلقون.
enum SearchKind {
  team,
  competition,
  channel,
  satellite,
  commentator;

  /// The value `types=` takes, and the follow kind of the same name.
  String get wireName => name;
}

/// One result row: what the row draws and where its tap goes. For a channel, [id] is the
/// representative carriage the server chose, so S6 opens on a carriage and lists the rest.
class SearchRow {
  const SearchRow({required this.id, required this.name, this.logo, this.subtitle});

  final int id;
  final String name;
  final String? logo;

  /// A team's main competition, a channel's satellite, a satellite's English name; null for
  /// the others.
  final String? subtitle;
}

/// One kind's rows, in the server's order (exact, then prefix, then similarity).
class SearchGroup {
  const SearchGroup(this.kind, this.rows);

  final SearchKind kind;
  final List<SearchRow> rows;
}

/// One answer: every kind's rows, each list possibly empty.
class SearchAnswer {
  const SearchAnswer({
    this.teams = const [],
    this.competitions = const [],
    this.channels = const [],
    this.satellites = const [],
    this.commentators = const [],
  });

  final List<SearchRow> teams;
  final List<SearchRow> competitions;
  final List<SearchRow> channels;
  final List<SearchRow> satellites;
  final List<SearchRow> commentators;

  List<SearchRow> of(SearchKind kind) => switch (kind) {
        SearchKind.team => teams,
        SearchKind.competition => competitions,
        SearchKind.channel => channels,
        SearchKind.satellite => satellites,
        SearchKind.commentator => commentators,
      };

  /// The groups that have rows, in [SearchKind]'s order: an empty group is not drawn.
  List<SearchGroup> get groups => [
        for (final kind in SearchKind.values)
          if (of(kind).isNotEmpty) SearchGroup(kind, of(kind)),
      ];

  bool get isEmpty => SearchKind.values.every((kind) => of(kind).isEmpty);
}
