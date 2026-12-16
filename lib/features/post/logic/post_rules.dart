import '../../../core/errors/failures.dart';
import '../../../data/models/enums/post_tag.dart';

/// Post limits (plan section 9, PHASE_015): a tag and text or a photo (or
/// both); a custom tag follows [customTagPattern].
class PostRules {
  const PostRules();

  static const int maxLength = 1500;
  static const int maxPostsPerDay = 10;
  static const int customTagMinLength = 2;
  static const int customTagMaxLength = 24;

  /// Letters of the Latin and Arabic scripts (Arabic, Urdu, Persian,
  /// Turkish, French…), digits and spaces. Same ranges as the database
  /// check (`20261216120000_post_edit_custom_tags_photo_only.sql`).
  static final RegExp customTagPattern = RegExp(
    '^[A-Za-z0-9À-ÖØ-öø-ɏ؀-ۿ'
    'ݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-﻿ ]+\$',
  );

  /// [value] trimmed with runs of spaces made single, as it is saved.
  static String normalizeCustomTag(String value) =>
      value.trim().replaceAll(RegExp(' {2,}'), ' ');

  /// Whether [value] (normalized) can be saved as a custom tag.
  bool isValidCustomTag(String value) {
    final tag = normalizeCustomTag(value);
    final length = tag.runes.length;
    return length >= customTagMinLength &&
        length <= customTagMaxLength &&
        customTagPattern.hasMatch(tag);
  }

  /// The first broken rule, or null when the post can be published.
  /// [customTag] is only read when [tag] is `PostTag.custom`; [postsToday]
  /// is 0 when editing (edits do not count).
  ValidationReason? validate({
    required String body,
    required PostTag? tag,
    required int postsToday,
    bool hasPhoto = false,
    String? customTag,
  }) {
    final trimmed = body.trim();
    if (trimmed.isEmpty && !hasPhoto) {
      return ValidationReason.postEmpty;
    }
    if (trimmed.length > maxLength) {
      return ValidationReason.postTooLong;
    }
    if (tag == null) {
      return ValidationReason.postTagMissing;
    }
    if (tag == PostTag.custom && !isValidCustomTag(customTag ?? '')) {
      return ValidationReason.customTagInvalid;
    }
    if (postsToday >= maxPostsPerDay) {
      return ValidationReason.dailyPostLimit;
    }
    return null;
  }

  bool canPublish({
    required String body,
    required PostTag? tag,
    bool hasPhoto = false,
    String? customTag,
  }) =>
      validate(
        body: body,
        tag: tag,
        postsToday: 0,
        hasPhoto: hasPhoto,
        customTag: customTag,
      ) ==
      null;
}
