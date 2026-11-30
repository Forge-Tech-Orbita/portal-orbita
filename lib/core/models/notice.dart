import 'package:cloud_firestore/cloud_firestore.dart';

enum NoticeCategory {
  academic('Acadêmico'),
  events('Eventos'),
  financial('Financeiro');

  const NoticeCategory(this.label);

  final String label;
}

/// Data e hora no fuso de Brasília (UTC-3, sem horário de verão desde 2019).
String formatBrasilia(DateTime value) {
  final local = value.toUtc().subtract(const Duration(hours: 3));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(local.day)}/${two(local.month)}/${local.year} · '
      '${two(local.hour)}:${two(local.minute)}';
}

class NoticeEvent {
  const NoticeEvent({
    required this.startsAt,
    required this.place,
    required this.askConfirmation,
  });

  final DateTime startsAt;
  final String place;
  final bool askConfirmation;

  /// Data, horário e local do evento.
  String get details => '${formatBrasilia(startsAt)} · $place';
}

class Notice {
  const Notice({
    required this.id,
    required this.title,
    required this.category,
    required this.body,
    required this.publishedAt,
    this.event,
    this.cancelled = false,
    this.author,
  });

  /// Valida o documento de `institutions/{i}/courses/{c}/notices/{id}`.
  factory Notice.fromMap(String id, Map<String, dynamic> data) {
    const allowed = {
      'title',
      'body',
      'category',
      'publishedAt',
      'status',
      'author',
      'event',
    };
    final title = data['title'];
    final body = data['body'];
    final category = data['category'];
    final publishedAt = data['publishedAt'];
    final status = data['status'];
    final author = data['author'];
    if (!RegExp(r'^[A-Za-z0-9_-]{1,60}$').hasMatch(id) ||
        !data.keys.every(allowed.contains) ||
        title is! String ||
        title.trim().isEmpty ||
        title.length > 120 ||
        body is! String ||
        body.length > 2000 ||
        category is! String ||
        !NoticeCategory.values.any((value) => value.name == category) ||
        publishedAt is! Timestamp ||
        (status != 'active' && status != 'cancelled') ||
        (author != null && (author is! String || author.length > 60))) {
      throw const FormatException('Aviso inválido.');
    }
    return Notice(
      id: id,
      title: title.trim(),
      category: NoticeCategory.values.byName(category),
      body: body,
      publishedAt: publishedAt.toDate(),
      cancelled: status == 'cancelled',
      author: author as String?,
      event: _event(data['event']),
    );
  }

  final String id;
  final String title;
  final NoticeCategory category;
  final String body;
  final DateTime publishedAt;
  final NoticeEvent? event;
  final bool cancelled;
  final String? author;

  String get dateText => formatBrasilia(publishedAt);

  bool get isEvent => event != null;
}

NoticeEvent? _event(Object? value) {
  if (value == null) return null;
  if (value is! Map ||
      !value.keys.every(
        const {'startsAt', 'place', 'askConfirmation'}.contains,
      )) {
    throw const FormatException('Evento inválido.');
  }
  final startsAt = value['startsAt'];
  final place = value['place'];
  final ask = value['askConfirmation'];
  if (startsAt is! Timestamp ||
      place is! String ||
      place.trim().isEmpty ||
      place.length > 100 ||
      ask is! bool) {
    throw const FormatException('Evento inválido.');
  }
  return NoticeEvent(
    startsAt: startsAt.toDate(),
    place: place.trim(),
    askConfirmation: ask,
  );
}
