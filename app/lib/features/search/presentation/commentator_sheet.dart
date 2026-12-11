import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/media_image.dart';
import '../../../core/format/clock.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/network/generated/models/commentator_detail.dart';
import '../../../core/network/generated/models/commentator_ref.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../../design/components/commentator_row.dart';
import '../../../design/components/match_row.dart';
import '../../../design/components/skeleton.dart';
import '../../../l10n/app_localizations.dart';
import '../../system/presentation/system_views.dart';
import '../data/search_providers.dart';

/// Opens S14's commentator sheet over the screen (research R12). S17 replaces it on D15.
Future<void> showCommentatorSheet(
  BuildContext context, {
  required int commentatorId,
  required String name,
}) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.madarColors.surface1,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.vertical(top: Radius.circular(MadarRadii.xl)),
      ),
      builder: (context) => CommentatorSheet(commentatorId: commentatorId, name: name),
    );

/// A commentator's photo, name, voice sample (when there is one) and upcoming matches, from
/// `GET /v1/commentators/{id}` (FR-024, FR-060).
class CommentatorSheet extends ConsumerWidget {
  const CommentatorSheet({super.key, required this.commentatorId, required this.name});

  final int commentatorId;

  /// The name from the result row, shown until the profile arrives.
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final detail = ref.watch(commentatorDetailProvider(commentatorId));
    final data = detail.value?.data;
    final now = ref.watch(clockProvider)();

    final Widget body;
    if (data != null) {
      body = _Upcoming(detail: data, now: now);
    } else if (detail.hasError) {
      final error = detail.error;
      body = SystemFailureView(
        failure: error is ApiFailure ? error : const ApiFailure(),
        onRetry: () => ref.invalidate(commentatorDetailProvider(commentatorId)),
      );
    } else {
      body = const Skeleton();
    }

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsetsDirectional.only(top: MadarSpace.s2),
                width: MadarSpace.s8 + MadarSpace.s2,
                height: MadarSpace.s1,
                decoration: BoxDecoration(
                  color: colors.dividerStrong,
                  borderRadius: BorderRadius.circular(MadarRadii.pill),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.all(MadarSpace.s4),
              child: data == null
                  ? CommentatorRowView(name: name, hasSample: false)
                  : _Profile(detail: data),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: MadarSpace.s5),
              child: Text(
                l.s14CommentatorUpcoming,
                style: MadarText.textLabel.copyWith(
                  color: colors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: MadarSpace.s2),
            Flexible(child: body),
          ],
        ),
      ),
    );
  }
}

/// The photo, the name and the play button: the shared [CommentatorRow] when there is a
/// voice sample, the plain row otherwise.
class _Profile extends StatelessWidget {
  const _Profile({required this.detail});

  final CommentatorDetail detail;

  @override
  Widget build(BuildContext context) {
    final audio = detail.audio;
    if (audio == null) {
      return CommentatorRowView(
        name: detail.name,
        avatar: mediaImage(context, detail.image),
        hasSample: false,
      );
    }
    return CommentatorRow(
      commentator: CommentatorRef(
        id: detail.id,
        name: detail.name,
        image: detail.image,
        audio: audio,
      ),
    );
  }
}

class _Upcoming extends StatelessWidget {
  const _Upcoming({required this.detail, required this.now});

  final CommentatorDetail detail;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final colors = context.madarColors;
    final matches = detail.upcoming;
    if (matches.isEmpty) {
      return Padding(
        padding: const EdgeInsetsDirectional.all(MadarSpace.s5),
        child: Text(
          l.s7NoUpcoming,
          style: MadarText.textCaption.copyWith(color: colors.textTertiary),
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsetsDirectional.only(
        start: MadarSpace.s4,
        end: MadarSpace.s4,
        bottom: MadarSpace.s4,
      ),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: MadarSpace.s2),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(MadarRadii.lg),
            child: MatchRow(
              match: match,
              now: now,
              onTap: () {
                // The router outlives the sheet's context, which the pop takes away.
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                unawaited(router.push('/match/${match.id}'));
              },
            ),
          ),
        );
      },
    );
  }
}
