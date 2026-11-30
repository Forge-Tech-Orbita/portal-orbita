import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/models/notice.dart';
import '../../../core/models/student_profile.dart';

abstract class NoticesRepository {
  Future<List<Notice>> loadNotices(StudentProfile profile);
}

/// Lê `institutions/{instituição}/courses/{curso}/notices` (somente leitura).
class FirebaseNoticesRepository implements NoticesRepository {
  static const limit = 20;

  @override
  Future<List<Notice>> loadNotices(StudentProfile profile) async {
    final courseId = profile.courseId;
    if (profile.institutionId.contains('/') ||
        courseId == null ||
        courseId.contains('/')) {
      throw StateError('Sessão acadêmica incompleta.');
    }
    final snapshot = await FirebaseFirestore.instance
        .collection(
          'institutions/${profile.institutionId}/courses/$courseId/notices',
        )
        .orderBy('publishedAt', descending: true)
        .limit(limit)
        .get(const GetOptions(source: Source.server));
    return [
      for (final document in snapshot.docs)
        Notice.fromMap(document.id, document.data()),
    ];
  }
}
