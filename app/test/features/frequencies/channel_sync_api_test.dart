import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar_sat/core/db/app_database.dart';
import 'package:madar_sat/core/network/api_failure.dart';
import 'package:madar_sat/core/network/generated/export.dart';
import 'package:madar_sat/core/network/swr_repository.dart';
import 'package:madar_sat/features/frequencies/data/channel_sync_api.dart';

import '../../fixtures/fake_http_adapter.dart';

Map<String, Object?> _row(int id, {Map<String, Object?>? frequency, String? note}) => {
      'id': id,
      'name': 'beIN SPORTS $id HD',
      'display_name': null,
      'logo': null,
      'category': 'sports',
      'satellite_id': 2,
      'frequency': frequency,
      'frequency_note': note,
      'access': 'encrypted',
      'provider': 'beIN',
      'package': 'beIN',
      'beam': null,
      'country': null,
      'frequency_changed_at': null,
    };

ResponseBody _page(
  Map<String, Object?> data, {
  Map<String, Object?> meta = const {},
  String? etag,
}) =>
    ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data, 'error': null, 'meta': meta}),
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
        if (etag != null) 'etag': [etag],
      },
    );

/// T071 / T073: the generated `/v1/channels/sync` behind `ChannelSyncApi`, against the
/// contract's shape (contracts/public-api.md): `meta.next_cursor` and `meta.more` from the
/// untyped meta, the stored ETag sent as this request's `If-None-Match`, a `304` as null and
/// `sync_reset` as its code.
void main() {
  late FakeHttpAdapter http;
  late AppDatabase database;
  late GeneratedChannelSyncApi api;

  setUp(() {
    http = FakeHttpAdapter();
    database = AppDatabase(NativeDatabase.memory(), now: () => DateTime.utc(2026, 12, 1, 9));
    api = GeneratedChannelSyncApi(SwrRepository(dio: fakeDio(http), database: database));
  });
  tearDown(() => database.close());

  test('a first page: no cursor, no ETag sent; rows, cursor, more and ETag read', () async {
    http.enqueue(
      (_) => _page(
        {
          'upserts': [
            _row(11, frequency: {'mhz': 11843, 'pol': 'H', 'sr': 27500}),
            // A terrestrial row: no DVB-S tuning, a note instead (B1's contract facts).
            _row(12, note: 'UHF 32'),
          ],
          'deleted_ids': <int>[],
          'reset': false,
        },
        meta: {'next_cursor': 'c1', 'more': true},
        etag: '"e1"',
      ),
    );

    final page = await api.fetch();

    final request = http.requests.single;
    expect(request.path, '/v1/channels/sync');
    expect(request.uri.queryParameters.containsKey('cursor'), isFalse);
    expect(http.ifNoneMatch(0), isNull);
    expect(page!.nextCursor, 'c1');
    expect(page.more, isTrue);
    expect(page.etag, '"e1"');
    expect(page.deletedIds, isEmpty);
    expect(page.upserts.map((c) => c.id), [11, 12]);
    expect(page.upserts.first.frequency?.mhz, 11843);
    expect(page.upserts.first.satelliteId, 2);
    expect(page.upserts.first.access, Access.encrypted);
    expect(page.upserts.last.frequency, isNull);
    expect(page.upserts.last.frequencyNote, 'UHF 32');
  });

  test('a delta sends its cursor and the stored ETag; a 304 is null', () async {
    http.enqueueNotModified(etag: '"e1"');

    final page = await api.fetch(cursor: 'c1', etag: '"e1"');

    expect(page, isNull);
    expect(http.requests.single.uri.queryParameters['cursor'], 'c1');
    expect(http.ifNoneMatch(0), '"e1"');
  });

  test('deleted ids come through with the page', () async {
    http.enqueue(
      (_) => _page(
        {'upserts': <Object?>[], 'deleted_ids': [4, 9], 'reset': false},
        meta: {'next_cursor': 'c2', 'more': false},
      ),
    );

    final page = await api.fetch(cursor: 'c1');

    expect(page!.deletedIds, [4, 9]);
    expect(page.more, isFalse);
    expect(page.etag, isNull);
  });

  test('400 sync_reset is an ApiFailure with that code', () async {
    http.enqueueError('sync_reset', status: 400);

    await expectLater(
      api.fetch(cursor: 'old'),
      throwsA(isA<ApiFailure>().having((f) => f.code, 'code', 'sync_reset')),
    );
  });

  test('a 200 without next_cursor in its meta is a failure, never a stored null', () async {
    http.enqueue(
      (_) => _page({'upserts': <Object?>[], 'deleted_ids': <int>[], 'reset': false}),
    );

    await expectLater(api.fetch(), throwsA(isA<ApiFailure>()));
  });
}
