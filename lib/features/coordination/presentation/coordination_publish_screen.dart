import 'package:flutter/material.dart';

import '../../../core/models/learning_material.dart';
import '../../../core/widgets/info_card.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/page_heading.dart';
import '../data/coordination.dart';
import '../data/coordination_mock.dart';

final _datePattern = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$');
final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

String? validateEventDate(String? value) {
  final match = _datePattern.firstMatch((value ?? '').trim());
  if (match == null) return 'Use o formato dd/mm/aaaa.';
  final day = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final year = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  final valid = date.day == day && date.month == month && date.year == year;
  return valid ? null : 'Data inválida.';
}

String? validateEventTime(String? value) =>
    _timePattern.hasMatch((value ?? '').trim()) ? null : 'Use hh:mm.';

/// Une data e horário já aprovados por [validateEventDate] e
/// [validateEventTime].
DateTime parseEventDateTime(String date, String time) {
  final [day, month, year] = date.trim().split('/').map(int.parse).toList();
  final [hour, minute] = time.trim().split(':').map(int.parse).toList();
  return DateTime(year, month, day, hour, minute);
}

String formatEventDateTime(DateTime value) {
  String pad(int number, [int width = 2]) =>
      number.toString().padLeft(width, '0');
  return '${pad(value.day)}/${pad(value.month)}/${pad(value.year, 4)} · '
      '${pad(value.hour)}:${pad(value.minute)}';
}

class CoordinationPublishScreen extends StatefulWidget {
  const CoordinationPublishScreen({
    super.key,
    required this.posts,
    required this.onPublished,
  });

  final List<CoursePost> posts;
  final ValueChanged<CoursePost> onPublished;

  @override
  State<CoordinationPublishScreen> createState() =>
      _CoordinationPublishScreenState();
}

class _CoordinationPublishScreenState extends State<CoordinationPublishScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _date = TextEditingController();
  final _time = TextEditingController();
  final _place = TextEditingController();
  final _description = TextEditingController();
  var _kind = PostKind.event;
  var _audience = coordinationAudiences.first;
  var _askConfirmation = true;
  bool _sending = false;

  bool get _isEvent => _kind == PostKind.event;

  Future<void> _publish() async {
    if (_sending || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    // shortcut: publicação simulada, sem envio real aos alunos.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;

    final now = DateTime.now();
    widget.onPublished(
      CoursePost(
        // shortcut: ID local da sessão, sem backend para gerar identificadores.
        id: now.microsecondsSinceEpoch.toString(),
        title: _title.text.trim(),
        description: _description.text.trim(),
        kind: _kind,
        audience: _audience.label,
        date:
            '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}',
        event: _isEvent
            ? (
                startsAt: parseEventDateTime(_date.text, _time.text),
                place: _place.text.trim(),
                askConfirmation: _askConfirmation,
              )
            : null,
      ),
    );
    for (final controller in [_title, _date, _time, _place, _description]) {
      controller.clear();
    }
    setState(() => _sending = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${_kind.label} salvo na lista local. '
            'Demonstração: nenhum aluno é notificado.',
          ),
        ),
      );
  }

  @override
  void dispose() {
    for (final controller in [_title, _date, _time, _place, _description]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeading(
              overline: 'Coordenação do curso',
              title: 'Eventos e comunicados',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final kind in PostKind.values)
                  ChoiceChip(
                    label: Text(kind.label),
                    selected: kind == _kind,
                    onSelected: _sending
                        ? null
                        : (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: 'Para quem',
              child: DropdownButtonFormField<AudienceOption>(
                initialValue: _audience,
                isExpanded: true,
                items: [
                  for (final option in coordinationAudiences)
                    DropdownMenuItem(
                      value: option,
                      child: Text(
                        option.label,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _audience = value!),
              ),
            ),
            const SizedBox(height: 12),
            LabeledField(
              label: 'Título',
              child: TextFormField(
                controller: _title,
                enabled: !_sending,
                validator: (value) => (value ?? '').trim().length < 5
                    ? 'Informe um título com ao menos 5 caracteres.'
                    : null,
              ),
            ),
            if (_isEvent) ...[
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 8,
                children: [
                  Expanded(
                    child: LabeledField(
                      label: 'Data',
                      child: TextFormField(
                        controller: _date,
                        enabled: !_sending,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(
                          hintText: 'dd/mm/aaaa',
                        ),
                        validator: validateEventDate,
                      ),
                    ),
                  ),
                  Expanded(
                    child: LabeledField(
                      label: 'Horário',
                      child: TextFormField(
                        controller: _time,
                        enabled: !_sending,
                        keyboardType: TextInputType.datetime,
                        decoration: const InputDecoration(hintText: 'hh:mm'),
                        validator: validateEventTime,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LabeledField(
                label: 'Local',
                child: TextFormField(
                  controller: _place,
                  enabled: !_sending,
                  validator: (value) =>
                      (value ?? '').trim().isEmpty ? 'Informe o local.' : null,
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.check),
                title: const Text('Pedir confirmação de presença'),
                value: _askConfirmation,
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _askConfirmation = value),
              ),
            ],
            const SizedBox(height: 12),
            LabeledField(
              label: 'Descrição',
              child: TextFormField(
                controller: _description,
                enabled: !_sending,
                minLines: 2,
                maxLines: 5,
                validator: (value) => (value ?? '').trim().length < 10
                    ? 'Descreva com ao menos 10 caracteres.'
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Demonstração local: a publicação fica só nesta sessão e não é '
              'enviada nem notificada aos alunos.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _sending ? null : _publish,
              icon: const Icon(Icons.send_outlined, size: 18),
              label: Text(
                _sending ? 'PUBLICANDO...' : 'Publicar na lista local',
              ),
            ),
            const SizedBox(height: 16),
            Text('Publicados', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            for (final post in widget.posts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InfoCard(
                  icon: post.kind == PostKind.event
                      ? Icons.event_outlined
                      : Icons.campaign_outlined,
                  title: post.title,
                  subtitle:
                      '${post.kind.label} · ${post.audience} · ${post.date}',
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _PostDetailScreen(post: post),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PostDetailScreen extends StatelessWidget {
  const _PostDetailScreen({required this.post});

  final CoursePost post;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final event = post.event;

    return Scaffold(
      appBar: AppBar(title: Text(post.kind.label)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(post.title, style: textTheme.titleLarge),
              const SizedBox(height: 12),
              InfoCard(
                icon: Icons.groups_outlined,
                title: post.audience,
                subtitle: 'Publicado em ${post.date}',
              ),
              if (event != null) ...[
                const SizedBox(height: 8),
                InfoCard(
                  icon: Icons.event_outlined,
                  title: formatEventDateTime(event.startsAt),
                  subtitle: event.askConfirmation
                      ? 'Pede confirmação de presença'
                      : 'Não pede confirmação de presença',
                ),
                const SizedBox(height: 12),
                Text('Local', style: textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(event.place, style: textTheme.bodyLarge),
              ],
              const SizedBox(height: 12),
              Text('Descrição', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(post.description, style: textTheme.bodyLarge),
              const SizedBox(height: 16),
              Text(
                'Demonstração local: este conteúdo não foi enviado aos alunos.',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
