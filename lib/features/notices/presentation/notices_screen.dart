import 'package:flutter/material.dart';

import '../../../core/models/notice.dart';
import '../../../core/widgets/notice_tile.dart';
import '../../../core/widgets/status_tag.dart';
import '../data/notices_controller.dart';

class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key});

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  // shortcut: confirmação de presença fica só nesta tela, sem persistência.
  final _confirmed = <String>{};

  void _toggle(Notice notice) {
    final confirmed = !_confirmed.contains(notice.id);
    setState(() {
      confirmed ? _confirmed.add(notice.id) : _confirmed.remove(notice.id);
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            confirmed
                ? 'Presença confirmada em ${notice.title}.'
                : 'Confirmação de presença cancelada.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final mural = NoticesScope.maybeOf(context);
    final notices = mural?.notices ?? const <Notice>[];
    final events = notices.where((notice) => notice.isEvent);
    final others = notices.where((notice) => !notice.isEvent).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Mural de avisos')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Comunicados e eventos do curso e da instituição',
                style: textTheme.bodySmall,
              ),
              if (mural != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: mural.loading ? null : mural.reload,
                    icon: const Icon(Icons.refresh),
                    label: Text(
                      mural.error == null
                          ? 'Atualizar avisos'
                          : 'Tentar novamente',
                    ),
                  ),
                ),
              if (mural?.loading ?? false)
                const Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Carregando avisos',
                  ),
                ),
              if (mural?.error != null) Text(mural!.error!),
              if (mural != null &&
                  !mural.loading &&
                  mural.error == null &&
                  notices.isEmpty)
                const Text('Nenhum aviso publicado para o seu curso.'),
              const SizedBox(height: 12),
              for (final event in events) ...[
                _EventCard(
                  notice: event,
                  confirmed: _confirmed.contains(event.id),
                  onToggle: () => _toggle(event),
                ),
                const SizedBox(height: 4),
              ],
              for (final (index, notice) in others.indexed) ...[
                if (index > 0) const Divider(),
                NoticeTile(notice: notice),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.notice,
    required this.confirmed,
    required this.onToggle,
  });

  final Notice notice;
  final bool confirmed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(notice.title, style: textTheme.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                const StatusTag(label: 'Evento', tone: TagTone.danger),
                if (notice.cancelled)
                  const StatusTag(label: 'Cancelado', tone: TagTone.neutral),
              ],
            ),
            const SizedBox(height: 6),
            Text(notice.body),
            Text(notice.event!.details, style: textTheme.bodySmall),
            const SizedBox(height: 10),
            if (notice.cancelled)
              const Text(
                'Evento cancelado: a presença não pode ser confirmada.',
              )
            else if (!notice.event!.askConfirmation)
              const SizedBox.shrink()
            else if (confirmed)
              OutlinedButton.icon(
                onPressed: onToggle,
                icon: const Icon(Icons.check),
                label: const Text('Presença confirmada'),
              )
            else
              FilledButton(
                onPressed: onToggle,
                child: const Text('Confirmar presença'),
              ),
            const SizedBox(height: 6),
            Text(
              '${notice.author ?? 'Instituição'} · ${notice.dateText}',
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
