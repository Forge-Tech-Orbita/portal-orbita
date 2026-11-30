import 'package:flutter/material.dart';

import '../models/student.dart';
import '../theme/orbita_colors.dart';
import 'decorative_barcode.dart';

class StudentIdCard extends StatelessWidget {
  const StudentIdCard({
    super.key,
    required this.student,
    this.compact = false,
    this.photo,
  });

  final Student student;
  final bool compact;
  final ImageProvider? photo;

  @override
  Widget build(BuildContext context) {
    final colors = OrbitaColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final placeholder = Semantics(
      label: 'Foto de ${student.name} não disponível',
      child: Icon(Icons.person_outline, color: colors.primary),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    student.institution,
                    style: textTheme.labelMedium?.copyWith(color: colors.text),
                  ),
                ),
                Icon(Icons.memory_outlined, size: 16, color: colors.success),
                const SizedBox(width: 4),
                Text(
                  'ATIVO',
                  style: textTheme.labelSmall?.copyWith(color: colors.alert),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: colors.primary.withValues(alpha: 0.08),
                    border: Border.all(color: colors.primary, width: 1.5),
                  ),
                  child: photo == null
                      ? placeholder
                      : ClipOval(
                          child: Image(
                            image: photo!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => placeholder,
                          ),
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(student.name, style: textTheme.titleSmall),
                      Text(
                        compact
                            ? student.course
                            : '${student.course} · ${student.period}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 20,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Matrícula', style: textTheme.labelSmall),
                      Text(student.registration),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Validade', style: textTheme.labelSmall),
                      Text(student.validUntil),
                    ],
                  ),
                  const DecorativeBarcode(),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
