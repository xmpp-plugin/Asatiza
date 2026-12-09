import 'package:asatiza/core/errors/failures.dart';
import 'package:asatiza/core/router/app_routes.dart';
import 'package:asatiza/core/session/push_target.dart';
import 'package:asatiza/data/models/enums/notification_type.dart';
import 'package:asatiza/data/models/enums/report_reason.dart';
import 'package:asatiza/data/models/enums/user_role.dart';
import 'package:asatiza/data/models/teacher_review.dart';
import 'package:asatiza/data/repositories/supabase/supabase_review_repository.dart';
import 'package:asatiza/data/repositories/supabase/supabase_notification_repository.dart';
import 'package:asatiza/features/chat/bloc/chat_cubit.dart';
import 'package:asatiza/features/connections/logic/connect_role_rules.dart';
import 'package:asatiza/features/reviews/bloc/teacher_reviews_cubit.dart';
import 'package:asatiza/features/reviews/bloc/teacher_reviews_state.dart';
import 'package:asatiza/features/reviews/bloc/write_review_cubit.dart';
import 'package:asatiza/features/reviews/bloc/write_review_state.dart';
import 'package:asatiza/features/reviews/logic/review_rules.dart';
import 'package:asatiza/features/safety/bloc/report_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/data/mock_profiles.dart';
import '../fakes/fake_block_repository.dart';
import '../fakes/mock_chat_repository.dart';
import '../fakes/mock_connection_repository.dart';
import '../fakes/mock_media_repository.dart';
import '../fakes/mock_profile_repository.dart';
import '../fakes/mock_review_repository.dart';
import '../fakes/mock_safety_repository.dart';
import '../helpers/test_app.dart';

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

TeacherReview _review(int rating, {bool hidden = false}) => TeacherReview(
  id: 'r$rating$hidden',
  teacherId: 't',
  studentId: 's$rating',
  rating: rating,
  createdAt: DateTime(2026, 12, 9),
  isHidden: hidden,
);

void main() {
  group('connection request roles (B)', () {
    test('requests only go to teachers', () {
      expect(
        ConnectRoleRules.canRequest(
          from: UserRole.student,
          to: UserRole.teacher,
        ),
        isTrue,
      );
      expect(
        ConnectRoleRules.canRequest(
          from: UserRole.teacher,
          to: UserRole.teacher,
        ),
        isTrue,
      );
      expect(
        ConnectRoleRules.canRequest(
          from: UserRole.teacher,
          to: UserRole.student,
        ),
        isFalse,
      );
      expect(
        ConnectRoleRules.canRequest(
          from: UserRole.student,
          to: UserRole.student,
        ),
        isFalse,
      );
    });

    test('mock refuses a request to a student', () async {
      final profiles = MockProfileRepository();
      final connections = MockConnectionRepository(profiles);
      await expectLater(
        connections.sendRequest(
          requesterId: MockIds.ahmed,
          receiverId: MockIds.yusuf,
        ),
        throwsA(
          isA<ValidationFailure>().having(
            (f) => f.reason,
            'reason',
            ValidationReason.requestNotAllowed,
          ),
        ),
      );
    });
  });

  group('review rules (C)', () {
    test('ratings, lengths and the 3-review summary', () {
      expect(ReviewRules.isValidRating(0), isFalse);
      expect(ReviewRules.isValidRating(5), isTrue);
      expect(ReviewRules.isValidComment('a' * 500), isTrue);
      expect(ReviewRules.isValidComment('a' * 501), isFalse);
      expect(ReviewRules.normalise('  '), isNull);
      expect(ReviewRules.showSummary(2), isFalse);
      expect(ReviewRules.showSummary(3), isTrue);
      final summary = ReviewRules.summary(<TeacherReview>[
        _review(5),
        _review(4),
        _review(4),
        _review(1, hidden: true),
      ]);
      expect(summary.count, 3);
      expect(summary.average, 4.3);
      expect(ReviewRules.summary(const <TeacherReview>[]).average, isNull);
    });

    test('Supabase error messages map to failures', () {
      expect(
        SupabaseReviewRepository.mapError('review_not_allowed:no_chat'),
        const ValidationFailure(ValidationReason.reviewNotAllowed),
      );
      expect(
        SupabaseReviewRepository.mapError('review_too_long'),
        const ValidationFailure(ValidationReason.reviewTooLong),
      );
      expect(
        SupabaseReviewRepository.mapError('reply_too_long'),
        const ValidationFailure(ValidationReason.replyTooLong),
      );
      expect(SupabaseReviewRepository.mapError('other'), isNull);
    });
  });

  group('review cubits (C)', () {
    late MockProfileRepository profiles;
    late MockConnectionRepository connections;
    late FakeBlockRepository blocks;
    late MockReviewRepository reviews;

    setUp(() {
      profiles = MockProfileRepository();
      connections = MockConnectionRepository(profiles);
      blocks = FakeBlockRepository();
      reviews = MockReviewRepository(profiles, connections, blocks: blocks);
    });

    test('a connected student writes, edits and deletes a review', () async {
      final list = TeacherReviewsCubit(
        reviews,
        teacherId: MockIds.ahmed,
        viewerId: MockIds.ayesha,
        viewerIsStudent: true,
      );
      await settle();
      expect(list.state.status, TeacherReviewsStatus.ready);
      expect(list.state.canWrite, isTrue);

      final write = WriteReviewCubit(
        reviews,
        teacherId: MockIds.ahmed,
        studentId: MockIds.ayesha,
      );
      expect(write.state.canSave, isFalse);
      write
        ..ratingChanged(5)
        ..commentChanged('Very patient teacher');
      await write.submit();
      expect(write.state.status, WriteReviewStatus.saved);
      await settle();
      final own = list.state.reviewBy(MockIds.ayesha)!;
      expect(own.rating, 5);
      expect(own.isEdited, isFalse);

      final edit = WriteReviewCubit(
        reviews,
        teacherId: MockIds.ahmed,
        studentId: MockIds.ayesha,
        existing: own,
      )..ratingChanged(4);
      await edit.submit();
      await settle();
      expect(list.state.reviewBy(MockIds.ayesha)!.rating, 4);
      expect(list.state.reviewBy(MockIds.ayesha)!.isEdited, isTrue);
      expect(list.state.reviews, hasLength(1));

      expect(await list.delete(own), isTrue);
      await settle();
      expect(list.state.reviews, isEmpty);
      await list.close();
      await write.close();
      await edit.close();
    });

    test('teachers and unconnected students cannot review', () async {
      expect(
        await reviews.canWriteReview(
          teacherId: MockIds.maryam,
          studentId: MockIds.ahmed,
        ),
        isFalse,
      );
      reviews.notChatted.add('${MockIds.ayesha}|${MockIds.ahmed}');
      expect(
        await reviews.canWriteReview(
          teacherId: MockIds.ahmed,
          studentId: MockIds.ayesha,
        ),
        isFalse,
      );
    });

    test('a block stops editing; a comment over 500 is refused', () async {
      final write = WriteReviewCubit(
        reviews,
        teacherId: MockIds.ahmed,
        studentId: MockIds.ayesha,
      )..ratingChanged(3);
      await write.submit();
      expect(write.state.status, WriteReviewStatus.saved);

      final long =
          WriteReviewCubit(
              reviews,
              teacherId: MockIds.ahmed,
              studentId: MockIds.ayesha,
            )
            ..ratingChanged(3)
            ..commentChanged('a' * 501);
      expect(long.state.canSave, isFalse);

      await blocks.blockUser(
        blockerId: MockIds.ayesha,
        blockedId: MockIds.ahmed,
      );
      final blocked = WriteReviewCubit(
        reviews,
        teacherId: MockIds.ahmed,
        studentId: MockIds.ayesha,
      )..ratingChanged(1);
      await blocked.submit();
      expect(blocked.state.status, WriteReviewStatus.editing);
      expect(blocked.state.error, ValidationReason.reviewNotAllowed);
      await write.close();
      await long.close();
      await blocked.close();
    });

    test('the teacher replies, edits and removes the reply', () async {
      final saved = await reviews.saveReview(
        teacherId: MockIds.ahmed,
        studentId: MockIds.ayesha,
        rating: 5,
      );
      final teacher = TeacherReviewsCubit(
        reviews,
        teacherId: MockIds.ahmed,
        viewerId: MockIds.ahmed,
        viewerIsStudent: false,
      );
      await settle();
      expect(teacher.state.canWrite, isFalse);
      expect(await teacher.reply(saved, 'JazakAllah khair'), isTrue);
      await settle();
      expect(teacher.state.reviews.single.reply, 'JazakAllah khair');
      expect(await teacher.reply(saved, 'a' * 501), isFalse);
      expect(teacher.state.error, ValidationReason.replyTooLong);
      teacher.errorShown();
      expect(await teacher.reply(saved, ''), isTrue);
      await settle();
      expect(teacher.state.reviews.single.reply, isNull);
      await teacher.close();
    });
  });

  group('chat block (A)', () {
    test('the blocker keeps a read-only chat; unblock restores it', () async {
      final profiles = MockProfileRepository();
      final connections = MockConnectionRepository(profiles);
      final blocks = FakeBlockRepository();
      final chats = MockChatRepository(connections, blocks: blocks);
      ChatCubit open(String viewer, String other) => ChatCubit(
        chats,
        profiles,
        media: MockMediaRepository(),
        blocks: blocks,
        picker: FakeImagePicker(),
        compressor: const FakeImageCompressor(),
        viewerId: viewer,
        otherId: other,
      );
      final cubit = open(MockIds.ayesha, MockIds.ahmed);
      await settle();
      expect(cubit.state.canSend, isTrue);
      expect(await cubit.block(), isTrue);
      await settle();
      expect(cubit.state.blockedByMe, isTrue);
      expect(cubit.state.canSend, isFalse);
      expect(cubit.state.messages, isNotEmpty);

      final other = open(MockIds.ahmed, MockIds.ayesha);
      await settle();
      expect(other.state.hidden, isTrue);
      expect(other.state.messages, isEmpty);

      expect(await cubit.unblock(), isTrue);
      await settle();
      expect(cubit.state.blockedByMe, isFalse);
      await cubit.close();
      await other.close();
    });
  });

  group('reports (A, C)', () {
    test('a person and a review can be reported', () async {
      final safety = MockSafetyRepository();
      final blocks = FakeBlockRepository();
      final person = ReportCubit(
        safety,
        blocks,
        authorId: MockIds.ahmed,
        reporterId: MockIds.ayesha,
      )..reasonSelected(ReportReason.spam);
      await person.submit();
      final review = ReportCubit(
        safety,
        blocks,
        authorId: MockIds.yusuf,
        reporterId: MockIds.ayesha,
        reviewId: 'review-1',
      )..reasonSelected(ReportReason.spam);
      await review.submit();
      expect(safety.reportedIds, <String>[MockIds.ahmed, 'review-1']);
      await person.close();
      await review.close();
    });
  });

  group('new review notification (C)', () {
    test('type and push route', () {
      expect(
        SupabaseNotificationRepository.typeFromDb('new_review'),
        NotificationType.newReview,
      );
      expect(
        PushTarget.route(<String, String>{
          'type': 'new_review',
          'teacher_id': 't1',
        }),
        AppRoutes.teacherReviews('t1'),
      );
      expect(PushTarget.route(<String, String>{'type': 'new_review'}), isNull);
    });
  });
}
