import 'package:equatable/equatable.dart';

import 'profile.dart';

/// A student's review of a teacher (PHASE_013): 1–5 stars, an optional
/// comment and the teacher's optional reply.
class TeacherReview extends Equatable {
  const TeacherReview({
    required this.id,
    required this.teacherId,
    required this.studentId,
    required this.rating,
    required this.createdAt,
    this.comment,
    this.reply,
    this.repliedAt,
    this.editedAt,
    this.isHidden = false,
    this.student,
  });

  final String id;
  final String teacherId;
  final String studentId;

  /// 1 to 5 stars.
  final int rating;
  final String? comment;

  /// The teacher's one reply.
  final String? reply;
  final DateTime? repliedAt;
  final DateTime createdAt;

  /// Set when the student changed the review ("Edited").
  final DateTime? editedAt;

  /// Hidden after 3 reports (or by the admin). Only the author and the
  /// teacher still see it.
  final bool isHidden;

  /// The author, when visible to the viewer (null across a block).
  final Profile? student;

  bool get isEdited => editedAt != null;

  @override
  List<Object?> get props => <Object?>[
    id,
    teacherId,
    studentId,
    rating,
    comment,
    reply,
    repliedAt,
    createdAt,
    editedAt,
    isHidden,
    student,
  ];
}
