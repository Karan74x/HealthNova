import 'package:flutter/material.dart';

import '../services/api_client.dart';

// Small pieces shared by the screens: the colour and type tokens, date text,
// status colours and the loading / error / empty states.

/// The app's palette. Warm paper neutrals for every surface, one ink-blue
/// accent taken from the HealthNova logo, and toned status colours that only
/// ever carry meaning.
class AppColors {
  AppColors._();

  // Paper neutrals
  static const Color paper = Color(0xFFF7F5F0); // page background
  static const Color surface = Color(0xFFFFFEFB); // cards, bars, sheets
  static const Color raised = Color(0xFFF0ECE4); // notes, pressed rows
  static const Color hairline = Color(0x1A1F1B16); // ink at 10%
  static const Color border = Color(0xFFDAD4C9); // input and button outlines

  // Ink, three roles
  static const Color ink = Color(0xFF1F1B16);
  static const Color inkSecondary = Color(0xFF5E554A);
  static const Color inkMuted = Color(0xFF7B7266);

  // The one accent: a deeper, calmer blue from the logo
  static const Color accent = Color(0xFF1F5FA6);
  static const Color accentSoft = Color(0xFFE6EDF6);
  static const Color accentInk = Color(0xFF174A84);

  // Status, toned to sit on paper
  static const Color positive = Color(0xFF2E7A4E);
  static const Color caution = Color(0xFF9E5A06);
  static const Color negative = Color(0xFFB3322A);
}

/// Times, dates, fees and counts line up like entries on a ward board.
const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

/// The type scale. Hierarchy comes from size and ink role, weights stay
/// between 400 and 600.
class AppText {
  AppText._();

  static const TextStyle pageTitle = TextStyle(
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static const TextStyle section = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static const TextStyle cardTitle = TextStyle(
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
  );
  static const TextStyle body = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: AppColors.ink,
  );
  static const TextStyle secondary = TextStyle(
    fontSize: 13,
    height: 1.4,
    color: AppColors.inkSecondary,
  );
  static const TextStyle meta = TextStyle(
    fontSize: 12,
    height: 1.35,
    color: AppColors.inkMuted,
    fontFeatures: tabularFigures,
  );
  static const TextStyle figure = TextStyle(
    fontSize: 15,
    height: 1.3,
    fontWeight: FontWeight.w500,
    color: AppColors.ink,
    fontFeatures: tabularFigures,
  );
}

const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "Wed, 21 Oct 2026"
String formatDate(DateTime? date) {
  if (date == null) return '—';
  return '${_weekdays[date.weekday - 1]}, ${date.day} ${_months[date.month - 1]} ${date.year}';
}

/// "21 Oct 2026, 2:15 PM"
String formatDateTime(DateTime? date) {
  if (date == null) return '—';
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  return '${date.day} ${_months[date.month - 1]} ${date.year}, $hour:$minute $period';
}

/// "Wed"
String weekdayShort(DateTime? date) => date == null ? '—' : _weekdays[date.weekday - 1];

/// "Oct"
String monthShort(DateTime? date) => date == null ? '' : _months[date.month - 1];

/// The message to show for any error thrown by an API call.
String errorText(Object error) {
  if (error is ApiException) return error.message;
  return 'Something went wrong. Please try again.';
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.negative : AppColors.ink,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Colour for an appointment status.
Color statusColor(String status) {
  switch (status) {
    case 'Approved':
      return AppColors.accent;
    case 'Completed':
      return AppColors.positive;
    case 'Rejected':
      return AppColors.negative;
    default:
      return AppColors.caution;
  }
}

/// Colour for a prediction risk level.
Color riskColor(String riskLevel) {
  switch (riskLevel) {
    case 'High':
      return AppColors.negative;
    case 'Moderate':
      return AppColors.caution;
    case 'Low':
      return AppColors.positive;
    default:
      return AppColors.inkMuted;
  }
}

/// The HealthNova cross from the logo, drawn flat in the accent.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    final arm = size * 0.36;
    final radius = Radius.circular(size * 0.1);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: arm,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.all(radius),
            ),
          ),
          Container(
            width: size,
            height: arm,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.all(radius),
            ),
          ),
        ],
      ),
    );
  }
}

/// The mark and the product name, as used at the top of sign-in screens.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key});

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        BrandMark(size: 20),
        SizedBox(width: 8),
        Text(
          'HealthNova',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: AppColors.ink,
          ),
        ),
      ],
    );
  }
}

/// A small label such as an appointment status or a risk level. The word
/// carries the meaning; the colour only helps it read at a glance.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          height: 1.3,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// A circle with someone's initials, used instead of profile photos.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.initials, this.radius = 24});

  final String initials;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.accentSoft,
      child: Text(
        initials,
        style: TextStyle(
          color: AppColors.accentInk,
          fontSize: radius * 0.6,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// A plain paper card with a hairline edge. Tappable when [onTap] is set.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// A section heading with an optional quiet link on the right.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: SizedBox(
        height: 40,
        child: Row(
          children: [
            Expanded(child: Text(title, style: AppText.section)),
            if (actionLabel != null && onAction != null)
              TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ),
      ),
    );
  }
}

/// A label and its value on one line, as on a patient file.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.labelWidth = 96,
  });

  final String label;
  final String value;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(label, style: AppText.secondary),
          ),
          Expanded(
            child: Text(
              value,
              style: AppText.body.copyWith(fontFeatures: tabularFigures),
            ),
          ),
        ],
      ),
    );
  }
}

/// A quiet note such as the medical disclaimer.
class NoteBox extends StatelessWidget {
  const NoteBox({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.raised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 18, color: AppColors.inkSecondary),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.secondary)),
        ],
      ),
    );
  }
}

/// A dropdown-style filter, such as "Sort  Experience".
class FilterMenu extends StatelessWidget {
  const FilterMenu({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      onSelected: onSelected,
      tooltip: label,
      itemBuilder: (context) {
        return options.map((choice) {
          return PopupMenuItem<String>(
            value: choice,
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: choice == selected
                      ? const Icon(Icons.check, color: AppColors.accent, size: 18)
                      : null,
                ),
                Text(choice),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        height: 36,
        padding: const EdgeInsets.only(left: 12, right: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: AppText.secondary),
            const SizedBox(width: 8),
            Text(
              selected,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.expand_more, size: 18, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

/// An error with a Try again button. Scrollable so pull-to-refresh still
/// works around it.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 32, color: AppColors.inkMuted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 32, color: AppColors.inkMuted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: AppText.secondary),
        ],
      ),
    );
  }
}

/// A risk check's score, worded so it is not mistaken for a real-world chance.
/// The models weight both outcomes equally in training, so a rare disease can
/// score high for someone whose actual chance of having it is small.
class RiskScoreCaption extends StatelessWidget {
  const RiskScoreCaption({super.key, required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Risk score: $score out of 100',
          style: AppText.figure.copyWith(fontSize: 14),
        ),
        const SizedBox(height: 4),
        const Text(
          'This compares your answers with people in a research study. '
          'It is not your chance of having the disease.',
          style: AppText.meta,
        ),
      ],
    );
  }
}

/// The 0 to 100 scale a risk score is read against, drawn like a strip on a
/// paper chart: the three bands, the patient's band in its colour and a tick
/// at the score. The bands match the prediction service (Moderate from 35,
/// High from 65).
class RiskScale extends StatelessWidget {
  const RiskScale({super.key, required this.riskLevel, this.score});

  final String riskLevel;
  final int? score;

  static const _bands = [
    (label: 'Low', from: 0, to: 35),
    (label: 'Moderate', from: 35, to: 65),
    (label: 'High', from: 65, to: 100),
  ];

  @override
  Widget build(BuildContext context) {
    final score = this.score;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final x = score == null ? null : width * score.clamp(0, 100) / 100;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 40,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The bands
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 24,
                    height: 8,
                    child: Row(
                      children: [
                        for (var i = 0; i < _bands.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: _bands[i].to - _bands[i].from,
                            child: Container(
                              decoration: BoxDecoration(
                                color: _bands[i].label == riskLevel
                                    ? riskColor(_bands[i].label)
                                    : riskColor(_bands[i].label)
                                        .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.horizontal(
                                  left: Radius.circular(i == 0 ? 4 : 0),
                                  right: Radius.circular(
                                    i == _bands.length - 1 ? 4 : 0,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // The tick at the score, with its figure above
                  if (x != null) ...[
                    Positioned(
                      left: (x - 1).clamp(0, width - 2),
                      top: 20,
                      width: 2,
                      height: 16,
                      child: const ColoredBox(color: AppColors.ink),
                    ),
                    Positioned(
                      left: (x - 20).clamp(0, width - 40),
                      top: 0,
                      width: 40,
                      child: Text(
                        '$score',
                        textAlign: TextAlign.center,
                        style: AppText.figure.copyWith(fontSize: 13),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < _bands.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: _bands[i].to - _bands[i].from,
                    child: Text(
                      _bands[i].label,
                      textAlign: i == 0
                          ? TextAlign.start
                          : i == _bands.length - 1
                              ? TextAlign.end
                              : TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: _bands[i].label == riskLevel
                            ? FontWeight.w500
                            : FontWeight.w400,
                        color: _bands[i].label == riskLevel
                            ? riskColor(_bands[i].label)
                            : AppColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

/// The result of a risk check: the level in words, the scale it was read
/// against, what the score means and what to do next.
class RiskResultPanel extends StatelessWidget {
  const RiskResultPanel({
    super.key,
    required this.riskLevel,
    required this.score,
    required this.advice,
    this.eyebrow,
    this.detail,
  });

  final String riskLevel;
  final int? score;
  final String advice;

  /// A small line above the level, such as the disease checked.
  final String? eyebrow;

  /// The model's own sentence, such as "High risk of diabetes".
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final score = this.score;
    final eyebrow = this.eyebrow;
    final detail = this.detail;
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (eyebrow != null) ...[
            Text(eyebrow, style: AppText.secondary),
            const SizedBox(height: 4),
          ],
          Text(
            '$riskLevel risk',
            style: TextStyle(
              fontSize: 28,
              height: 1.15,
              fontWeight: FontWeight.w500,
              color: riskColor(riskLevel),
            ),
          ),
          if (detail != null && detail.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(detail, style: AppText.body.copyWith(color: AppColors.inkSecondary)),
          ],
          const SizedBox(height: 20),
          RiskScale(riskLevel: riskLevel, score: score),
          if (score != null) ...[
            const SizedBox(height: 16),
            RiskScoreCaption(score: score),
          ],
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 16),
          Text(advice, style: AppText.body),
        ],
      ),
    );
  }
}
