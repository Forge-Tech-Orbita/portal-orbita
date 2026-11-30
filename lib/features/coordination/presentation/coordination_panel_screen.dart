import 'package:flutter/material.dart';

import '../../../core/theme/orbita_colors.dart';
import '../../../core/widgets/account_avatar.dart';
import '../../../core/widgets/info_card.dart';
import '../../../core/widgets/metric_tile.dart';
import '../../../core/widgets/status_tag.dart';
import '../data/coordination_mock.dart';

class CoordinationPanelScreen extends StatelessWidget {
  const CoordinationPanelScreen({
    super.key,
    required this.name,
    required this.onPublishEvent,
    required this.onPostMaterial,
    required this.onOpenRiskClasses,
  });

  final String name;
  final VoidCallback onPublishEvent;
  final VoidCallback onPostMaterial;
  final VoidCallback onOpenRiskClasses;

  @override
  Widget build(BuildContext context) {
    final colors = OrbitaColors.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Coordenação · $coordinationCourse',
                      style: textTheme.bodySmall,
                    ),
                    Text(name, style: textTheme.titleLarge),
                  ],
                ),
              ),
              AccountAvatar(
                initials: name
                    .trim()
                    .split(RegExp(r'\s+'))
                    .take(2)
                    .map((part) => part.characters.first.toUpperCase())
                    .join(),
                name: name,
                role: 'Coordenação',
              ),
              IconButton(
                tooltip: 'Encerrar sessão',
                color: colors.secondary,
                onPressed: () => signOut(context),
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          const Text('Turmas, indicadores e participantes demonstrativos'),
          const SizedBox(height: 12),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: MetricTile(
                  value: '${coursePanel.activeClasses}',
                  label: 'Turmas ativas',
                ),
              ),
              Expanded(
                child: MetricTile(
                  value: coursePanel.average,
                  label: 'Média geral',
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: MetricTile(
                  value: coursePanel.attendance,
                  label: 'Frequência',
                ),
              ),
              Expanded(
                child: MetricTile(
                  value: '${coursePanel.studentsAtRisk}',
                  label: 'Alunos em risco',
                  valueColor: colors.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: onPublishEvent,
                icon: const Icon(Icons.campaign_outlined, size: 18),
                label: const Text('Publicar evento'),
              ),
              OutlinedButton.icon(
                onPressed: onPostMaterial,
                icon: const Icon(Icons.upload_outlined, size: 18),
                label: const Text('Postar material'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Pendências', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          InfoCard(
            icon: Icons.warning_amber_outlined,
            iconColor: colors.alert,
            title:
                '${coursePanel.lowAttendanceStudents} alunos com frequência abaixo de 75%',
            subtitle: 'Dados do sistema acadêmico',
            trailing: const StatusTag(label: 'Atenção', tone: TagTone.danger),
            onTap: onOpenRiskClasses,
          ),
          const SizedBox(height: 8),
          InfoCard(
            icon: Icons.event_outlined,
            title: 'Semana de Tecnologia em $featuredEventDaysLeft dias',
            subtitle:
                'Evento publicado · $featuredEventConfirmations confirmações',
            trailing: const StatusTag(label: 'Evento', tone: TagTone.info),
            onTap: onPublishEvent,
          ),
          const SizedBox(height: 12),
          Text(
            'Indicadores agregados · sem dados pessoais nesta tela',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
