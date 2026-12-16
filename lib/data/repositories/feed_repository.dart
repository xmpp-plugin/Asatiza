import '../models/comment.dart';
import '../models/enums/post_tag.dart';
import '../models/post.dart';

/// Feed posts, likes, comments (plan section 9). The Supabase implementation
/// enforces limits, blocks and auto-hide in the database (PHASE_010). Throws
/// only `Failure` subtypes. Posts hidden by reports are never returned,
/// except to their author (`Post.isUnderReview`).
abstract interface class FeedRepository {
  /// Emits the first [limit] visible posts as seen by [viewerId]
  /// (`likedByMe` set), now and after every change made through this
  /// repository, in feed order (plan section 9): posts from the viewer's
  /// connections first, newest first, then everyone else's, newest first
  /// (see `FeedOrdering`). Ask again with a larger [limit] to load more.
  Stream<List<Post>> watchPosts({required String viewerId, int limit = 20});

  /// [authorId]'s visible posts, newest first (profiles); emits like
  /// [watchPosts].
  Stream<List<Post>> watchPostsBy({
    required String authorId,
    required String viewerId,
  });

  /// Visible posts whose text or tag contains [query], newest first.
  Future<List<Post>> searchPosts({
    required String query,
    required String viewerId,
  });

  /// Emits one post for [viewerId]. Errors with `NotFoundFailure`.
  Stream<Post> watchPost({required String postId, required String viewerId});

  /// Emits a post's comments and replies, oldest first, now and after every
  /// change (live while subscribed in the Supabase implementation).
  Stream<List<Comment>> watchComments({
    required String postId,
    required String viewerId,
  });

  /// Likes or unlikes [postId] for [userId]. Throws `NotFoundFailure`.
  Future<void> toggleLike({required String postId, required String userId});

  /// Likes or unlikes a comment. Throws `NotFoundFailure`.
  Future<void> toggleCommentLike({
    required String commentId,
    required String userId,
  });

  /// Adds a comment, or a reply when [parentId] is given (a reply to a reply
  /// is attached to its top-level comment: one level), and returns it.
  /// Throws `ValidationFailure` with `commentEmpty` or `dailyCommentLimit`
  /// (100 in 24 hours), or `NotFoundFailure`.
  Future<Comment> addComment({
    required String postId,
    required String authorId,
    required String body,
    String? parentId,
  });

  /// Deletes [userId]'s own post (with its likes, comments and photo).
  /// Throws `NotFoundFailure` for someone else's post.
  Future<void> deletePost({required String postId, required String userId});

  /// Deletes [userId]'s own comment (and its replies). Throws
  /// `NotFoundFailure` otherwise.
  Future<void> deleteComment({
    required String commentId,
    required String userId,
  });

  /// Publishes a post ([imagePath] from `MediaRepository.uploadPostImage`)
  /// and returns it. A post needs a tag and text or a photo (or both);
  /// [customTag] is the text of a `PostTag.custom` tag (ignored otherwise).
  /// Throws `ValidationFailure` with `postEmpty` (no text and no photo),
  /// `postTooLong`, `postTagMissing`, `customTagInvalid` or
  /// `dailyPostLimit` (10 in 24 hours).
  Future<Post> createPost({
    required String authorId,
    required String body,
    required PostTag? tag,
    String? imagePath,
    String? customTag,
  });

  /// Replaces [userId]'s own post's text, tag and photo ([imagePath] null =
  /// no photo; the caller removes a replaced photo file) and returns it with
  /// `editedAt` set. Same input rules as [createPost]; never counts toward
  /// the daily limit and never changes likes, comments, `createdAt` or
  /// `isUnderReview` (PHASE_015). Throws `ValidationFailure` with
  /// `postEmpty`, `postTooLong`, `postTagMissing` or `customTagInvalid`, or
  /// `NotFoundFailure` when the post is gone or not [userId]'s.
  Future<Post> updatePost({
    required String postId,
    required String userId,
    required String body,
    required PostTag? tag,
    String? imagePath,
    String? customTag,
  });
}
