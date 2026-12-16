import 'package:asatiza/core/errors/failures.dart';
import 'package:asatiza/data/models/enums/post_tag.dart';
import 'package:asatiza/data/models/enums/report_reason.dart';
import 'package:asatiza/data/repositories/supabase/supabase_feed_repository.dart';
import 'package:asatiza/data/repositories/supabase/supabase_safety_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // No network: only row mapping and the public-URL builder are used.
  final repo = SupabaseFeedRepository(
    SupabaseClient('https://example.supabase.co', 'public-test-key'),
  );

  test('tags map to snake_case database values', () {
    expect(SupabaseFeedRepository.tagToDb(PostTag.tajweedTip), 'tajweed_tip');
    expect(
      SupabaseFeedRepository.tagToDb(PostTag.classAnnouncement),
      'class_announcement',
    );
    expect(SupabaseFeedRepository.tagToDb(PostTag.hifz), 'hifz');
  });

  test('report reasons map to snake_case database values', () {
    expect(
      SupabaseSafetyRepository.reasonToDb(ReportReason.hateOrHarassment),
      'hate_or_harassment',
    );
    expect(
      SupabaseSafetyRepository.reasonToDb(ReportReason.somethingElse),
      'something_else',
    );
  });

  test('a feed row maps to a Post with a public photo URL', () {
    final post = repo.postFromRow(<String, dynamic>{
      'id': 'p-1',
      'author_id': 'a',
      'body': 'Assalamu alaikum',
      'tag': 'tajweed_tip',
      'arabic_verse': null,
      'image_path': 'a/post_1.jpg',
      'like_count': 3,
      'comment_count': 2,
      'is_hidden': true,
      'created_at': '2026-11-27T10:00:00Z',
      'liked_by_me': true,
    });
    expect(post.tag, PostTag.tajweedTip);
    expect(post.imageUrl, contains('/post-images/a/post_1.jpg'));
    expect(post.isUnderReview, isTrue);
    expect(post.likeCount, 3);
    expect(post.commentCount, 2);
    expect(post.likedByMe, isTrue);
  });

  test('new preset tags map to the PHASE_015 database keys', () {
    expect(
      SupabaseFeedRepository.tagToDb(PostTag.nooraniQaida),
      'noorani_qaida',
    );
    expect(
      SupabaseFeedRepository.tagToDb(PostTag.studyResource),
      'study_resource',
    );
    expect(SupabaseFeedRepository.tagToDb(PostTag.custom), 'custom');
    expect(
      SupabaseFeedRepository.mapError('custom_tag_invalid'),
      const ValidationFailure(ValidationReason.customTagInvalid),
    );
  });

  test('custom tag, edited time and photo-only rows map (PHASE_015)', () {
    Map<String, dynamic> row(Map<String, dynamic> extra) => <String, dynamic>{
      'id': 'p-2',
      'author_id': 'a',
      'body': '',
      'tag': 'custom',
      'image_path': 'a/post_2.jpg',
      'is_hidden': false,
      'created_at': '2026-12-16T10:00:00Z',
      ...extra,
    };
    final post = repo.postFromRow(
      row(<String, dynamic>{
        'custom_tag': 'Hifz circle',
        'edited_at': '2026-12-16T11:00:00Z',
      }),
    );
    expect(post.tag, PostTag.custom);
    expect(post.customTag, 'Hifz circle');
    expect(post.editedAt, DateTime.parse('2026-12-16T11:00:00Z'));
    expect(post.body, isEmpty);
    // Never stored, but a custom tag without text falls back to Reminder.
    final noText = repo.postFromRow(row(<String, dynamic>{}));
    expect(noText.tag, PostTag.reminder);
    expect(noText.customTag, isNull);
    expect(noText.editedAt, isNull);
    // A preset row ignores a stray custom_tag value.
    final preset = repo.postFromRow(
      row(<String, dynamic>{'tag': 'dua', 'custom_tag': 'x'}),
    );
    expect(preset.tag, PostTag.dua);
    expect(preset.customTag, isNull);
  });

  test('a comment row maps to a Comment', () {
    final c = SupabaseFeedRepository.commentFromRow(<String, dynamic>{
      'id': 'c-1',
      'post_id': 'p-1',
      'author_id': 'b',
      'body': 'JazakAllahu khairan',
      'like_count': 1,
      'created_at': '2026-11-27T10:05:00Z',
    }, likedByMe: true);
    expect(c.postId, 'p-1');
    expect(c.likeCount, 1);
    expect(c.likedByMe, isTrue);
    expect(c.isReply, isFalse);
    final reply = SupabaseFeedRepository.commentFromRow(<String, dynamic>{
      'id': 'c-2',
      'post_id': 'p-1',
      'author_id': 'a',
      'body': 'Reply',
      'like_count': 0,
      'created_at': '2026-11-27T10:06:00Z',
      'parent_id': 'c-1',
    });
    expect(reply.parentId, 'c-1');
    expect(reply.isReply, isTrue);
  });

  test('database rule messages map to failures', () {
    Failure? map(String m) => SupabaseFeedRepository.mapError(m);
    expect(map('not_found'), const NotFoundFailure());
    expect(
      map('post_empty'),
      const ValidationFailure(ValidationReason.postEmpty),
    );
    expect(
      map('post_too_long'),
      const ValidationFailure(ValidationReason.postTooLong),
    );
    expect(
      map('post_tag_missing'),
      const ValidationFailure(ValidationReason.postTagMissing),
    );
    expect(
      map('daily_post_limit'),
      const ValidationFailure(ValidationReason.dailyPostLimit),
    );
    expect(
      map('comment_empty'),
      const ValidationFailure(ValidationReason.commentEmpty),
    );
    expect(
      map('daily_comment_limit'),
      const ValidationFailure(ValidationReason.dailyCommentLimit),
    );
    expect(map('invalid_image'), const UnexpectedFailure());
    expect(map('anything else'), isNull);
  });
}
