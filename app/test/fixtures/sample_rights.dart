import 'dart:convert';

import 'package:madar_sat/core/network/generated/export.dart';

import 'sample_satellites.dart';

/// S11's data as `/v1/rights-holders`, `/v1/rights-holders/{id}` and `/v1/competitions`
/// send it (D7 contract: `competitions_preview`, `competitions_count`, `package_count`, a
/// carriage's `package`). Everything is synthetic.

const NamedRef premierLeague = NamedRef(id: 21, name: 'الدوري الإنجليزي الممتاز', logo: null);
const NamedRef laLiga = NamedRef(id: 22, name: 'الدوري الإسباني', logo: null);
const NamedRef championsLeague = NamedRef(id: 23, name: 'دوري أبطال أوروبا', logo: null);
const NamedRef ligue1 = NamedRef(id: 24, name: 'الدوري الفرنسي', logo: null);
const NamedRef cafChampions = NamedRef(id: 25, name: 'دوري أبطال أفريقيا', logo: null);

/// One `/v1/rights-holders` entry: beIN SPORTS with 20 competitions, 4 previewed, and 3
/// packages by default.
RightsHolder sampleListedHolder({
  int id = 3,
  String name = 'beIN SPORTS',
  List<NamedRef> preview = const [premierLeague, laLiga, championsLeague, ligue1],
  int competitionsCount = 20,
  int packageCount = 3,
}) =>
    RightsHolder(
      id: id,
      name: name,
      logo: null,
      sortOrder: id,
      competitionsPreview: preview,
      competitionsCount: competitionsCount,
      packageCount: packageCount,
    );

List<Object?> rightsHoldersJson(List<RightsHolder> holders) =>
    jsonDecode(jsonEncode([for (final holder in holders) holder.toJson()])) as List<Object?>;

/// `GET /v1/rights-holders/3`: two carriages, the first on Nilesat and Badr with its primary
/// listed second (so a test sees the app put it first), the second with no tuning.
RightsHolderDetail sampleHolderDetail({
  int id = 3,
  String name = 'beIN SPORTS',
  List<NamedRef> competitions = const [
    premierLeague,
    laLiga,
    championsLeague,
    ligue1,
    cafChampions,
  ],
  int? competitionsCount,
  List<RightsHolderCarriage>? carriages,
}) =>
    RightsHolderDetail(
      id: id,
      name: name,
      logo: null,
      sortOrder: id,
      competitions: competitions,
      competitionsPreview: competitions.take(4).toList(),
      competitionsCount: competitionsCount ?? competitions.length,
      packageCount: 2,
      carriages: carriages ??
          const [
            RightsHolderCarriage(
              id: 5512,
              access: Access.encrypted,
              beam: null,
              package: 'beIN Premium',
              satellites: [nilesatRef, badrRef],
              frequencies: [
                RightsHolderFrequency(mhz: 11013, pol: Polarization.h, sr: 27500, isPrimary: false),
                RightsHolderFrequency(mhz: 11054, pol: Polarization.h, sr: 27500, isPrimary: true),
                RightsHolderFrequency(mhz: 12245, pol: Polarization.v, sr: 27500, isPrimary: false),
              ],
            ),
            RightsHolderCarriage(
              id: 5513,
              access: Access.free,
              beam: null,
              package: null,
              satellites: [hotbirdRef],
              frequencies: [],
            ),
          ],
    );

Map<String, Object?> rightsHolderDetailJson(RightsHolderDetail detail) =>
    jsonDecode(jsonEncode(detail.toJson())) as Map<String, Object?>;

/// `/v1/competitions`: three football competitions.
List<Competition> sampleCompetitions() => const [
      Competition(
        id: 12,
        name: 'الدوري المصري الممتاز',
        logo: null,
        priority: 1,
        sport: Sport.football,
      ),
      Competition(
        id: 25,
        name: 'دوري أبطال أفريقيا',
        logo: null,
        priority: 2,
        sport: Sport.football,
      ),
      Competition(
        id: 21,
        name: 'الدوري الإنجليزي الممتاز',
        logo: null,
        priority: 3,
        sport: Sport.football,
      ),
    ];

List<Object?> competitionsJson(List<Competition> competitions) =>
    jsonDecode(jsonEncode([for (final c in competitions) c.toJson()])) as List<Object?>;
