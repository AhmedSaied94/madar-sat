import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/db/app_database.dart';
import '../../../core/db/database_provider.dart';
import '../../../core/network/generated/models/access.dart';
import '../../../core/network/generated/models/beam.dart';
import '../../../core/network/generated/models/category.dart';
import '../../../core/network/generated/models/channel_carriage.dart';
import '../../../core/network/generated/models/frequency.dart';
import '../../../core/network/generated/models/kind.dart';
import '../../../core/network/generated/models/polarization.dart';
import '../../../core/network/generated/models/satellite.dart';
import '../../../core/network/generated/models/satellite_ref.dart';

part 'carriage_table.g.dart';

/// True once a full channel sync has filled the table (`channels.synced_at` is set).
///
/// Until then S5.2 keeps its network document (plan "Risks"): a half-synced table would
/// show a satellite with channels missing.
@riverpod
Stream<bool> carriageTableReady(Ref ref) => ref
    .watch(appDatabaseProvider)
    .watchCarriagesSyncedAt()
    .map((syncedAt) => syncedAt != null)
    .distinct();

/// The satellite reference a carriage row names, from a `/v1/satellites` entry.
SatelliteRef satelliteRefOf(Satellite satellite) => SatelliteRef(
      id: satellite.id,
      nameAr: satellite.nameAr,
      nameEn: satellite.nameEn,
      orbitalPosition: satellite.orbitalPosition,
      slug: satellite.slug,
    );

/// A table row as the `ChannelCarriage` S5.2's rows and S6's carriage card already draw.
///
/// The sync sends satellite and terrestrial carriages alike, with no `kind`, and nothing
/// S5.2 or S6 draws reads it: a terrestrial row has no tuning and shows its frequency note.
/// [satellite] comes from the cached satellites list; it is null when that list does not
/// hold the satellite.
ChannelCarriage carriageFromRow(StoredCarriage row, {SatelliteRef? satellite}) {
  final mhz = row.frequencyMhz;
  final polarization = row.polarization;
  final symbolRate = row.symbolRate;
  return ChannelCarriage(
    id: row.id,
    kind: Kind.satellite,
    name: row.name,
    displayName: row.displayName,
    logo: row.logo,
    category: row.category == null ? null : Category.fromJson(row.category!),
    satellite: satellite,
    frequency: mhz == null || polarization == null || symbolRate == null
        ? null
        : Frequency(mhz: mhz, pol: Polarization.fromJson(polarization), sr: symbolRate),
    frequencyNote: row.frequencyNote,
    frequencyChangedAt: row.frequencyChangedAt?.toUtc(),
    access: row.access == null ? null : Access.fromJson(row.access!),
    provider: row.provider,
    package: row.package,
    beam: row.beam == null ? null : Beam.fromJson(row.beam!),
    country: row.country,
  );
}
