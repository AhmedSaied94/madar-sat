import 'package:flutter/material.dart';

import '../../../core/format/digits.dart';
import '../../../core/network/api_failure.dart';
import '../../../core/theme/madar_tokens.dart';
import '../../system/presentation/system_views.dart';

/// An S11 read with no copy that failed: no connection, or the API's code in words, with
/// «إعادة المحاولة». Anything that is not an [ApiFailure] is a load failure (constitution III).
class RightsFailure extends StatelessWidget {
  const RightsFailure({super.key, required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    return error is ApiFailure
        ? SystemFailureView(failure: error, onRetry: onRetry)
        : LoadFailedView(onRetry: onRetry);
  }
}

/// A section title on S11 («أقماري», «حقوق البث» 20, «الترددات»), read as a heading. It sits
/// in its list's own padding, so it adds no side inset.
class RightsSectionHeading extends StatelessWidget {
  const RightsSectionHeading({super.key, required this.title, this.count});

  final String title;

  /// Shown after the title in Western digits («حقوق البث 20»).
  final int? count;

  @override
  Widget build(BuildContext context) {
    final colors = context.madarColors;
    final count = this.count;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: MadarSpace.s5, bottom: MadarSpace.s2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(title, style: MadarText.heading2.copyWith(color: colors.textPrimary)),
            if (count != null) ...[
              const SizedBox(width: MadarSpace.s2),
              Text(
                MadarDigits.plain(count),
                style: MadarText.textCaption.copyWith(color: colors.textTertiary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
