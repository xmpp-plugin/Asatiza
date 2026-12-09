import '../../../data/models/enums/user_role.dart';

/// Who may send a connection request (PHASE_013, owner decision): requests
/// only go TO a teacher — student → teacher and teacher → teacher. Teachers
/// and students never ask a student; a student's connections start from
/// the student. The database enforces the same rule
/// (`send_connection_request`, `request_not_allowed`). Pure.
abstract final class ConnectRoleRules {
  /// True when someone with role [from] may ask someone with role [to].
  static bool canRequest({required UserRole from, required UserRole to}) =>
      to == UserRole.teacher;
}
