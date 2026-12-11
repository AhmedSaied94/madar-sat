import '../../../core/network/generated/models/search_hit.dart';
import '../../../core/network/swr_repository.dart';
import '../domain/search_results.dart';

/// `GET /v1/search?q` (contracts/public-api.md): every kind at its default 5 hits, as
/// S14 groups them. The screen depends on this, not on the generated client, so its tests
/// answer with a fake.
abstract interface class SearchApi {
  /// The answer for [query], which the caller has already checked is at least 2 letters
  /// after `normalizeSearch`. Throws `ApiFailure` (offline, `search_query_invalid`, ...).
  Future<SearchAnswer> search(String query);
}

/// [SearchApi] over the generated `searchV1SearchGet`. A hit carries no type: its kind is
/// the group it is listed under.
class GeneratedSearchApi implements SearchApi {
  const GeneratedSearchApi(this._repository);

  final SwrRepository _repository;

  @override
  Future<SearchAnswer> search(String query) async {
    final results = await _repository.search(query);
    return SearchAnswer(
      teams: _rows(results.teams),
      competitions: _rows(results.competitions),
      channels: _rows(results.channels),
      satellites: _rows(results.satellites),
      commentators: _rows(results.commentators),
    );
  }

  static List<SearchRow> _rows(List<SearchHit> hits) => [
        for (final hit in hits)
          SearchRow(id: hit.id, name: hit.name, logo: hit.logo, subtitle: hit.subtitle),
      ];
}
