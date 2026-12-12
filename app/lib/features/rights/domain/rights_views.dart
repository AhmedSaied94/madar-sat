/// S11 Broadcast rights (FR-061, contracts/app-screens.md "S11"): what each screen lists,
/// worked out from the API's models with no Flutter, drift or network in sight.
library;

import '../../../core/network/generated/models/access.dart';
import '../../../core/network/generated/models/competition.dart';
import '../../../core/network/generated/models/rights_holder.dart';
import '../../../core/network/generated/models/rights_holder_detail.dart';
import '../../../core/network/generated/models/rights_holder_frequency.dart';
import '../../../core/network/generated/models/satellite_ref.dart';
import '../../frequencies/domain/search_normalize.dart';

/// S11.1's two segments, kept in the URL as `?by=satellite|competition`.
enum RightsBy {
  satellite,
  competition;

  /// The segment a URL asks for: anything but `competition` is by satellite.
  static RightsBy fromQuery(String? value) =>
      value == RightsBy.competition.name ? RightsBy.competition : RightsBy.satellite;
}

/// What `/rights` shows, all of it in the URL (contracts/app-screens.md "S11"): S11.1's
/// segment, and once a satellite or a competition is chosen, its holders.
///
/// `/rights?by=competition` is S11.3's list; `/rights?by=satellite&satellite_id=5` is the
/// holders on satellite 5. An id that isn't a whole positive number is ignored.
class RightsQuery {
  const RightsQuery({this.by = RightsBy.satellite, this.satelliteId, this.competitionId});

  const RightsQuery.satellite(int id) : this(by: RightsBy.satellite, satelliteId: id);

  const RightsQuery.competition(int id) : this(by: RightsBy.competition, competitionId: id);

  /// Reads a route's query. A chosen satellite wins over a chosen competition, and decides
  /// the segment.
  factory RightsQuery.parse(Map<String, String> query) {
    final satelliteId = _id(query['satellite_id']);
    if (satelliteId != null) return RightsQuery.satellite(satelliteId);
    final competitionId = _id(query['competition_id']);
    if (competitionId != null) return RightsQuery.competition(competitionId);
    return RightsQuery(by: RightsBy.fromQuery(query['by']));
  }

  final RightsBy by;
  final int? satelliteId;
  final int? competitionId;

  /// True once a satellite or a competition is chosen: the screen lists its holders.
  bool get listsHolders => satelliteId != null || competitionId != null;

  /// The route that shows this, for `push` and `replace`.
  String get location => Uri(
        path: '/rights',
        queryParameters: {
          'by': by.name,
          if (satelliteId != null) 'satellite_id': '$satelliteId',
          if (competitionId != null) 'competition_id': '$competitionId',
        },
      ).toString();

  static final RegExp _idPattern = RegExp(r'^[1-9]\d{0,9}$');

  static int? _id(String? value) =>
      value != null && _idPattern.hasMatch(value) ? int.parse(value) : null;

  @override
  bool operator ==(Object other) =>
      other is RightsQuery &&
      other.by == by &&
      other.satelliteId == satelliteId &&
      other.competitionId == competitionId;

  @override
  int get hashCode => Object.hash(by, satelliteId, competitionId);
}

/// S11.3's list filtered on the device with S5's folding (hamza, tashkeel, tatweel), so
/// «الدورى» finds «الدوري». An empty query keeps every competition.
List<Competition> filterCompetitions(List<Competition> all, String query) {
  final folded = normalizeSearch(query);
  if (folded.isEmpty) return all;
  return [
    for (final competition in all)
      if (normalizeSearch(competition.name).contains(folded)) competition,
  ];
}

/// A holder row's line: the first competitions the server previews (at most 4) and how
/// many more it holds, «+N».
class HolderPreview {
  const HolderPreview({required this.names, required this.more});

  factory HolderPreview.of(RightsHolder holder) {
    final names = [for (final competition in holder.competitionsPreview) competition.name];
    final more = holder.competitionsCount - names.length;
    return HolderPreview(names: names, more: more > 0 ? more : 0);
  }

  final List<String> names;
  final int more;
}

/// One S11.4 card: one carriage on one satellite, with its tunings primary first.
class CarriageCard {
  const CarriageCard({
    required this.carriageId,
    required this.satellite,
    required this.access,
    required this.package,
    required this.frequencies,
  });

  final int carriageId;
  final SatelliteRef satellite;
  final Access access;
  final String? package;

  /// The primary first, then the rest in the server's order.
  final List<RightsHolderFrequency> frequencies;
}

/// S11.4's «الترددات»: a card per carriage per satellite, in the server's order. A
/// carriage on no satellite, or with no tuning, has nothing to show and no card.
List<CarriageCard> carriageCards(RightsHolderDetail detail) => [
      for (final carriage in detail.carriages)
        if (carriage.frequencies.isNotEmpty)
          for (final satellite in carriage.satellites)
            CarriageCard(
              carriageId: carriage.id,
              satellite: satellite,
              access: carriage.access,
              package: carriage.package,
              frequencies: [
                ...carriage.frequencies.where((frequency) => frequency.isPrimary),
                ...carriage.frequencies.where((frequency) => !frequency.isPrimary),
              ],
            ),
    ];

/// How many satellites a holder's cards are on, for the header's «على قمرين».
int satelliteCount(List<CarriageCard> cards) =>
    {for (final card in cards) card.satellite.id}.length;
