import '../../../core/network/api_failure.dart';
import '../domain/search_results.dart';

/// `GET /v1/search?q` (contracts/public-api.md): every kind at its default 5 hits, as
/// S14 groups them.
///
/// The screen and its tests depend on this, not on the generated client, so the switch to
/// the generated `searchV1SearchGet` once B1's contract is merged (T071) is one adapter:
/// map each `SearchHit` onto a [SearchRow] and the envelope's `error.code` onto
/// `ApiFailure`, as `SwrRepository` does.
abstract interface class SearchApi {
  /// The answer for [query], which the caller has already checked is at least 2 letters
  /// after `normalizeSearch`. Throws `ApiFailure` (offline, `search_query_invalid`, ...).
  Future<SearchAnswer> search(String query);
}

/// Until the generated client has `/v1/search` (B1's T026, this lane's T071), every search
/// fails as the server being unreachable, so S14 shows its error state and its recent
/// searches. Removed by T071.
class ContractPendingSearchApi implements SearchApi {
  const ContractPendingSearchApi();

  @override
  Future<SearchAnswer> search(String query) async => throw const ApiFailure();
}
