import 'dart:async';

import 'package:asatiza/core/errors/failures.dart';
import 'package:asatiza/data/models/enums/user_role.dart';
import 'package:asatiza/data/models/teacher_review.dart';
import 'package:asatiza/data/repositories/review_repository.dart';

import 'fake_block_repository.dart';
import 'mock_connection_repository.dart';
import 'mock_profile_repository.dart';

/// In-memory [ReviewRepository] with the database rules (PHASE_013): a
/// student reviews a connected teacher (chat history is not modelled; use
/// [chatted] to drop a pair), one review per pair, no block, 500
/// characters, one teacher reply.
class MockReviewRepository implements ReviewRepository {
  MockReviewRepository(
    this._profiles,
    this._connections, {
    FakeBlockRepository? blocks,
    DateTime? now,
  }) : _blocks = blocks,
       _now = now;

  final MockProfileRepository _profiles;
  final MockConnectionRepository _connections;
  final FakeBlockRepository? _blocks;
  final DateTime? _now;
  final Map<String, TeacherReview> _reviews = <String, TeacherReview>{};
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _next = 0;

  /// Pairs (`student|teacher`) treated as "not chatted yet".
  final Set<String> notChatted = <String>{};

  DateTime get _time => _now ?? DateTime.now();

  bool _blocked(String a, String b) => _blocks?.blockedEitherWay(a, b) ?? false;

  Future<bool> _roles(String student, String teacher) async {
    try {
      final s = await _profiles.getProfile(student);
      final t = await _profiles.getProfile(teacher);
      return s.role == UserRole.student &&
          t.role == UserRole.teacher &&
          s.isActive &&
          t.isActive;
    } on NotFoundFailure {
      return false;
    }
  }

  Future<List<TeacherReview>> _list(String teacherId) async {
    final list = <TeacherReview>[
      for (final r in _reviews.values)
        if (r.teacherId == teacherId)
          TeacherReview(
            id: r.id,
            teacherId: r.teacherId,
            studentId: r.studentId,
            rating: r.rating,
            comment: r.comment,
            reply: r.reply,
            repliedAt: r.repliedAt,
            createdAt: r.createdAt,
            editedAt: r.editedAt,
            isHidden: r.isHidden,
            student: (await _profiles.getProfiles(<String>[
              r.studentId,
            ])).firstOrNull,
          ),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Stream<List<TeacherReview>> watchReviews(String teacherId) {
    late final StreamController<List<TeacherReview>> controller;
    StreamSubscription<void>? changes;
    Future<void> load() async {
      final list = await _list(teacherId);
      if (!controller.isClosed) {
        controller.add(list);
      }
    }

    controller = StreamController<List<TeacherReview>>(
      onListen: () {
        changes = _changes.stream.listen((_) => load());
        load();
      },
      onCancel: () async {
        await changes?.cancel();
        await controller.close();
      },
    );
    return controller.stream;
  }

  @override
  Future<bool> canWriteReview({
    required String teacherId,
    required String studentId,
  }) async =>
      await _roles(studentId, teacherId) &&
      !_blocked(studentId, teacherId) &&
      _connections.acceptedIdsOf(studentId).contains(teacherId) &&
      !notChatted.contains('$studentId|$teacherId');

  TeacherReview? _pair(String teacherId, String studentId) {
    for (final r in _reviews.values) {
      if (r.teacherId == teacherId && r.studentId == studentId) {
        return r;
      }
    }
    return null;
  }

  @override
  Future<TeacherReview> saveReview({
    required String teacherId,
    required String studentId,
    required int rating,
    String? comment,
  }) async {
    if (rating < 1 || rating > 5) {
      throw const ValidationFailure(ValidationReason.reviewNotAllowed);
    }
    final text = comment?.trim();
    if ((text?.length ?? 0) > 500) {
      throw const ValidationFailure(ValidationReason.reviewTooLong);
    }
    final existing = _pair(teacherId, studentId);
    final allowed = existing == null
        ? await canWriteReview(teacherId: teacherId, studentId: studentId)
        : await _roles(studentId, teacherId) && !_blocked(studentId, teacherId);
    if (!allowed) {
      throw const ValidationFailure(ValidationReason.reviewNotAllowed);
    }
    final review = TeacherReview(
      id: existing?.id ?? 'review-${_next++}',
      teacherId: teacherId,
      studentId: studentId,
      rating: rating,
      comment: (text?.isEmpty ?? true) ? null : text,
      reply: existing?.reply,
      repliedAt: existing?.repliedAt,
      createdAt: existing?.createdAt ?? _time,
      editedAt: existing == null ? null : _time,
      isHidden: existing?.isHidden ?? false,
    );
    _reviews[review.id] = review;
    _changes.add(null);
    return review;
  }

  @override
  Future<void> deleteReview({
    required String reviewId,
    required String studentId,
  }) async {
    if (_reviews[reviewId]?.studentId != studentId) {
      throw const NotFoundFailure();
    }
    _reviews.remove(reviewId);
    _changes.add(null);
  }

  @override
  Future<TeacherReview> reply({
    required String reviewId,
    required String teacherId,
    String? reply,
  }) async {
    final r = _reviews[reviewId];
    if (r == null ||
        r.teacherId != teacherId ||
        _blocked(teacherId, r.studentId)) {
      throw const NotFoundFailure();
    }
    final text = reply?.trim();
    if ((text?.length ?? 0) > 500) {
      throw const ValidationFailure(ValidationReason.replyTooLong);
    }
    final empty = text?.isEmpty ?? true;
    final updated = TeacherReview(
      id: r.id,
      teacherId: r.teacherId,
      studentId: r.studentId,
      rating: r.rating,
      comment: r.comment,
      reply: empty ? null : text,
      repliedAt: empty ? null : _time,
      createdAt: r.createdAt,
      editedAt: r.editedAt,
      isHidden: r.isHidden,
    );
    _reviews[reviewId] = updated;
    _changes.add(null);
    return updated;
  }

  /// Account deletion removes their reviews (cascade).
  void removeUser(String userId) {
    _reviews.removeWhere(
      (_, r) => r.studentId == userId || r.teacherId == userId,
    );
    _changes.add(null);
  }
}
