import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Chip para elegir una opción: día, horario, filtro, duración (branding.md, sección 6).
///
/// - Con [onTap]: se puede tocar. Si [selected] es true, fondo primario claro y borde de 2 px.
/// - Sin [onTap]: solo informativo, sin borde de botón.
///
///   AppChoiceChip(
///     label: formatShortDate(day),
///     selected: day == _selectedDay,
///     onTap: () => setState(() => _selectedDay = day),
///   )
class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  // Área táctil mínima (branding.md, sección 9).
  static const double _minHeight = 48;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(AppRadius.sm);
    final isInteractive = onTap != null;

    final Color background;
    final Color borderColor;
    final double borderWidth;
    if (selected) {
      background = AppColors.primaryLight;
      borderColor = AppColors.primary;
      borderWidth = 2;
    } else if (isInteractive) {
      background = AppColors.surface;
      borderColor = AppColors.border;
      borderWidth = 1;
    } else {
      background = AppColors.background;
      borderColor = AppColors.background;
      borderWidth = 1;
    }

    return Semantics(
      button: isInteractive,
      selected: selected,
      child: Material(
        color: background,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor, width: borderWidth),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: textTheme.labelLarge?.copyWith(
                    color: selected ? AppColors.primaryDark : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
