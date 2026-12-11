import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/network/api_failure.dart';
import 'package:madar_sat/core/network/swr_repository.dart';
import 'package:madar_sat/features/search/data/search_api.dart';
import 'package:madar_sat/features/search/domain/search_results.dart';

import '../../fixtures/fake_http_adapter.dart';

Map<String, Object?> _hit(int id, String name, {String? subtitle}) =>
    {'id': id, 'name': name, 'logo': null, 'subtitle': subtitle};

/// T071 / T076: the generated `/v1/search` behind `SearchApi`. A hit has no type: its kind
/// is the group it is listed under (B1's contract facts).
void main() {
  late FakeHttpAdapter http;
  late AppDatabase database;
  late GeneratedSearchApi api;

  setUp(() {
    http = FakeHttpAdapter();
    database = AppDatabase(NativeDatabase.memory(), now: () => DateTime.utc(2026, 12, 1, 9));
    api = GeneratedSearchApi(SwrRepository(dio: fakeDio(http), database: database));
  });
  tearDown(() => database.close());

  test('sends q and maps each group onto its kind, in the server order', () async {
    http.enqueueData({
      'teams': [
        _hit(5, 'الأهلي', subtitle: 'الدوري المصري الممتاز'),
        _hit(6, 'البنك الأهلي'),
      ],
      'competitions': <Object?>[],
      'channels': [_hit(3, 'Al Ahly TV', subtitle: 'نايل سات')],
      'satellites': <Object?>[],
      'commentators': [_hit(9, 'أحمد الأهلي')],
    });

    final answer = await api.search('الاهلي');

    final request = http.requests.single;
    expect(request.path, '/v1/search');
    expect(request.uri.queryParameters['q'], 'الاهلي');
    expect(http.ifNoneMatch(0), isNull);
    expect(answer.groups.map((g) => g.kind), [
      SearchKind.team,
      SearchKind.channel,
      SearchKind.commentator,
    ]);
    expect(answer.teams.map((r) => r.id), [5, 6]);
    expect(answer.teams.first.subtitle, 'الدوري المصري الممتاز');
    expect(answer.channels.single.name, 'Al Ahly TV');
  });

  test('422 search_query_invalid is an ApiFailure with that code', () async {
    http.enqueueError('search_query_invalid', status: 422);

    await expectLater(
      api.search('x' * 300),
      throwsA(isA<ApiFailure>().having((f) => f.code, 'code', 'search_query_invalid')),
    );
  });

  test('offline is an ApiFailure', () async {
    http.enqueueOffline();

    await expectLater(api.search('الاهلي'), throwsA(isA<ApiFailure>()));
  });

  test('a body the models cannot read is an ApiFailure, not a TypeError', () async {
    http.enqueueData(<Object?>[]);

    await expectLater(api.search('الاهلي'), throwsA(isA<ApiFailure>()));
  });
}
