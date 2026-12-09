import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failures.dart';
import '../../models/enums/media_bucket.dart';
import '../../models/teacher_review.dart';
import '../review_repository.dart';
import 'profile_row_mapper.dart';
import 'supabase_failure_mapper.dart';

/// [ReviewRepository] on `public.teacher_reviews`
/// (`supabase/migrations/20261209120200_teacher_reviews.sql`).
///
/// Reads go through RLS; every write is a database function that checks the
/// rules (student → teacher, connected, chatted both ways, no block, one
/// review per pair, one reply). No Realtime: a stream loads on subscribe and
/// after every change made through this repository.
class SupabaseReviewRepository implements ReviewRepository {
  SupabaseReviewRepository(
    this._client, {
    ProfileRowMapper rows = const ProfileRowMapper(),
    SupabaseFailureMapper failures = const SupabaseFailureMapper(),
  }) : _rows = rows,
       _failures = failures;

  final SupabaseClient _client;
  final ProfileRowMapper _rows;
  final SupabaseFailureMapper _failures;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// The review with its author's profile (two foreign keys to `profiles`,
  /// so the author's is named).
  static const String _select =
      '*, student:profiles!teacher_reviews_student_id_fkey(*)';

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on PostgrestException catch (error) {
      throw mapError(error.message) ?? _failures.map(error);
    } catch (error) {
      throw _failures.map(error);
    }
  }

  /// The `Failure` for a rule message raised by the review functions, or
  /// null for anything else.
  @visibleForTesting
  static Failure? mapError(String message) => switch (message) {
    'review_too_long' => const ValidationFailure(
      ValidationReason.reviewTooLong,
    ),
    'reply_too_long' => const ValidationFailure(ValidationReason.replyTooLong),
    'not_found' => const NotFoundFailure(),
    _ when message.startsWith('review_not_allowed') => const ValidationFailure(
      ValidationReason.reviewNotAllowed,
    ),
    _ => null,
  };

  TeacherReview _review(Map<String, dynamic> row) {
    final studentRow = row['student'];
    final student = studentRow is Map<String, dynamic>
        ? _rows.fromRow(studentRow)
        : null;
    final path = student?.photoPath;
    DateTime? time(String key) =>
        row[key] == null ? null : DateTime.parse(row[key] as String);
    return TeacherReview(
      id: row['id'] as String,
      teacherId: row['teacher_id'] as String,
      studentId: row['student_id'] as String,
      rating: row['rating'] as int,
      comment: row['comment'] as String?,
      reply: row['reply'] as String?,
      repliedAt: time('replied_at'),
      createdAt: DateTime.parse(row['created_at'] as String),
      editedAt: time('edited_at'),
      isHidden: (row['is_hidden'] as bool?) ?? false,
      student: student == null || path == null
          ? student
          : student.copyWith(
              photoUrl: _client.storage
                  .from(MediaBucket.avatars.id)
                  .getPublicUrl(path),
            ),
    );
  }

  /// Maps a function result (the bare row) or a selected row.
  @visibleForTesting
  TeacherReview fromRow(Map<String, dynamic> row) => _review(row);

  Future<List<TeacherReview>> _load(String teacherId) => _guard(() async {
    final rows = await _client
        .from('teacher_reviews')
        .select(_select)
        .eq('teacher_id', teacherId)
        .order('created_at', ascending: false);
    return rows.map(_review).toList();
  });

  @override
  Stream<List<TeacherReview>> watchReviews(String teacherId) {
    late final StreamController<List<TeacherReview>> controller;
    StreamSubscription<void>? changes;
    Future<void> reload() async {
      try {
        final list = await _load(teacherId);
        if (!controller.isClosed) {
          controller.add(list);
        }
      } on Failure catch (failure) {
        if (!controller.isClosed) {
          controller.addError(failure);
        }
      }
    }

    controller = StreamController<List<TeacherReview>>(
      onListen: () {
        changes = _changes.stream.listen((_) => unawaited(reload()));
        unawaited(reload());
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
  }) async {
    if (studentId != _client.auth.currentUser?.id) {
      return false;
    }
    final reason = await _guard(
      () => _client.rpc<String?>(
        'review_eligibility',
        params: <String, dynamic>{'p_teacher': teacherId},
      ),
    );
    return reason == null;
  }

  @override
  Future<TeacherReview> saveReview({
    required String teacherId,
    required String studentId,
    required int rating,
    String? comment,
  }) async {
    if (studentId != _client.auth.currentUser?.id) {
      throw const NotFoundFailure();
    }
    final text = comment?.trim();
    if (text != null && text.length > 500) {
      throw const ValidationFailure(ValidationReason.reviewTooLong);
    }
    final row = await _guard(
      () => _client.rpc<Map<String, dynamic>>(
        'save_teacher_review',
        params: <String, dynamic>{
          'p_teacher': teacherId,
          'p_rating': rating,
          'p_comment': (text?.isEmpty ?? true) ? null : text,
        },
      ),
    );
    _changes.add(null);
    return _review(row);
  }

  @override
  Future<void> deleteReview({
    required String reviewId,
    required String studentId,
  }) async {
    if (studentId != _client.auth.currentUser?.id) {
      throw const NotFoundFailure();
    }
    await _guard(
      () => _client.rpc<void>(
        'delete_teacher_review',
        params: <String, dynamic>{'p_id': reviewId},
      ),
    );
    _changes.add(null);
  }

  @override
  Future<TeacherReview> reply({
    required String reviewId,
    required String teacherId,
    String? reply,
  }) async {
    if (teacherId != _client.auth.currentUser?.id) {
      throw const NotFoundFailure();
    }
    final text = reply?.trim();
    if (text != null && text.length > 500) {
      throw const ValidationFailure(ValidationReason.replyTooLong);
    }
    final row = await _guard(
      () => _client.rpc<Map<String, dynamic>>(
        'reply_to_teacher_review',
        params: <String, dynamic>{
          'p_id': reviewId,
          'p_reply': (text?.isEmpty ?? true) ? null : text,
        },
      ),
    );
    _changes.add(null);
    return _review(row);
  }
}
