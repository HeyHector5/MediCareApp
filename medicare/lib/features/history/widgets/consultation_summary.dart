import 'package:flutter/material.dart';
import 'package:medicare/core/theme/app_colors.dart';
import 'package:medicare/core/theme/app_spacing.dart';
import 'package:medicare/core/widgets/widgets.dart';
import 'package:medicare/models/models.dart';

/// Summary of a recorded consultation (the `consultation` field of an
/// appointment): "Diagnóstico", "Notas del médico" and "Recomendaciones",
/// each in its own [AppCard]. Read-only.
///
/// Reusable from any screen, for patients and doctors (for example, ERIC's
/// patient history on the doctor side):
///
/// ```dart
/// import 'package:medicare/features/history/widgets/consultation_summary.dart';
///
/// final consultation = appointment.consultation;
/// if (consultation != null) ConsultationSummary(consultation: consultation)
/// ```
///
/// - Only pass it when `appointment.consultation != null` (it only exists
///   when the appointment is `completed`). Show your own message otherwise.
/// - It has no Scaffold, padding or scroll of its own: put it inside a
///   `ListView` or `SingleChildScrollView` that already has the 16 side margin.
/// - It fills the available width. Empty fields show a short neutral text
///   ("El médico no agregó notas."), so the three cards always appear.
class ConsultationSummary extends StatelessWidget {
  const ConsultationSummary({super.key, required this.consultation});

  final Consultation consultation;

  @override
  Widget build(BuildContext context) {
    final diagnosis = consultation.diagnosis.trim();
    final notes = consultation.notes.trim();
    final recommendations = consultation.recommendations
        .map((r) => r.trim())
        .where((r) => r.isNotEmpty)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SummarySection(
          title: 'Diagnóstico',
          child: diagnosis.isEmpty
              ? const _MissingText('El médico no registró un diagnóstico.')
              : _BodyText(diagnosis),
        ),
        const SizedBox(height: AppSpacing.md),
        _SummarySection(
          title: 'Notas del médico',
          child: notes.isEmpty
              ? const _MissingText('El médico no agregó notas.')
              : _BodyText(notes),
        ),
        const SizedBox(height: AppSpacing.md),
        _SummarySection(
          title: 'Recomendaciones',
          child: recommendations.isEmpty
              ? const _MissingText('El médico no agregó recomendaciones.')
              : _RecommendationList(recommendations),
        ),
      ],
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    );
  }
}

class _BodyText extends StatelessWidget {
  const _BodyText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: Theme.of(context).textTheme.bodyMedium);
  }
}

class _MissingText extends StatelessWidget {
  const _MissingText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
    );
  }
}

class _RecommendationList extends StatelessWidget {
  const _RecommendationList(this.recommendations);

  final List<String> recommendations;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < recommendations.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: Text('•', style: style)),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(recommendations[i], style: style)),
            ],
          ),
        ],
      ],
    );
  }
}
