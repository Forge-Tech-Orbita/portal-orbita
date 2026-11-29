import '../../../core/constants/institution_catalog.dart';

enum StaffRole { professor, coordination, admin }

class StaffProfile {
  const StaffProfile({
    required this.name,
    required this.role,
    required this.institutionId,
  });

  factory StaffProfile.fromMap(String email, Map<String, Object?> data) {
    final name = data['name'];
    final institutionId = data['institutionId'];
    final role = StaffRole.values.asNameMap()[data['role']];
    final registration = email.split('@').first.split('.').last;
    if (data['active'] != true ||
        name is! String ||
        name.trim().isEmpty ||
        institutionId is! String ||
        role == null ||
        technicalEmail(institutionId, registration) != email) {
      throw const FormatException('Vínculo de funcionário inválido.');
    }
    return StaffProfile(name: name, role: role, institutionId: institutionId);
  }

  final String name;
  final StaffRole role;
  final String institutionId;
}
