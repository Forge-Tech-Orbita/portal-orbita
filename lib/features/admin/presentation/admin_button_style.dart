import 'package:flutter/material.dart';

import '../../../core/theme/orbita_colors.dart';

ButtonStyle adminButtonStyle(BuildContext context) {
  final colors = OrbitaColors.of(context);
  return FilledButton.styleFrom(
    backgroundColor: colors.text,
    foregroundColor: colors.surface,
  );
}
