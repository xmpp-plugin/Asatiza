import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/comment.dart';
import '../../../data/models/post.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import 'post_detail_state.dart';

/// One post with its comments; like, comment, comment-like and delete
/// (own post / comment) actions.
class PostDetailCubit extends Cubit<PostDetailState> {
  PostDetailCubit(
    this._feed,
    this._profiles, {
    required this.postId,
    required this.viewerId,
  }) : super(const PostDetailState()) {
    _listen();
  }

  final FeedRepository _feed;
  final ProfileRepository _profiles;
  final String postId;
  final String viewerId;

  StreamSubscription<Post>? _postSub;
  StreamSubscription<List<Comment>>? _commentsSub;

  // The latest data of each stream. Kept here (not read back from [state]
  // after an await) so that two loads finishing out of order can never
  // replace each other's results (PHASE_010 fix).
  Post? _post;
  List<Comment> _comments = const <Comment>[];

  void _listen() {
    _postSub = _feed.watchPost(postId: postId, viewerId: viewerId).listen(
      (post) {
        _post = post;
        unawaited(_publish());
      },
      onError: (Object error) => _emit(
        state.copyWith(
          status: error is NotFoundFailure
              ? PostDetailStatus.notFound
              : PostDetailStatus.error,
        ),
      ),
    );
    _commentsSub = _feed
        .watchComments(postId: postId, viewerId: viewerId)
        .listen(
          (comments) {
            _comments = comments;
            unawaited(_publish());
          },
          onError: (Object _) =>
              _emit(state.copyWith(status: PostDetailStatus.error)),
        );
  }

  void _emit(PostDetailState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  /// Loads any missing author profiles, then shows the **current** post and
  /// comments with every profile loaded so far (merged, never replaced).
  Future<void> _publish() async {
    final missing = <String>{
      ?_post?.authorId,
      ..._comments.map((c) => c.authorId),
    }.where((id) => !state.people.containsKey(id)).toSet();
    var failed = false;
    if (missing.isNotEmpty) {
      try {
        final loaded = await _profiles.getProfiles(missing);
        _emit(
          state.copyWith(
            people: <String, Profile>{
              ...state.people,
              for (final p in loaded) p.id: p,
            },
          ),
        );
      } on Failure {
        failed = true;
      }
    }
    if (isClosed) {
      return;
    }
    final post = _post;
    // The author's profile is needed to show the post; without it, offer a
    // retry instead of an endless skeleton.
    final authorMissing =
        post != null && !state.people.containsKey(post.authorId);
    emit(
      state.copyWith(
        status: post == null
            ? PostDetailStatus.loading
            : (authorMissing && failed)
            ? PostDetailStatus.error
            : PostDetailStatus.ready,
        post: post,
        comments: _comments,
      ),
    );
  }

  /// "Try again" after an error: subscribes to the post and comments again.
  Future<void> retry() async {
    await _postSub?.cancel();
    await _commentsSub?.cancel();
    _emit(state.copyWith(status: PostDetailStatus.loading));
    _listen();
  }

  Future<void> toggleLike() async {
    try {
      await _feed.toggleLike(postId: postId, userId: viewerId);
    } on Failure {
      // Reflected by the post stream.
    }
  }

  Future<void> toggleCommentLike(String commentId) async {
    try {
      await _feed.toggleCommentLike(commentId: commentId, userId: viewerId);
    } on Failure {
      // Reflected by the comments stream.
    }
  }

  /// Posts a comment, or a reply to [parentId]; true when it was posted.
  Future<bool> addComment(String body, {String? parentId}) async {
    if (body.trim().isEmpty || state.sending) {
      return false;
    }
    emit(state.copyWith(sending: true, error: () => null));
    try {
      await _feed.addComment(
        postId: postId,
        authorId: viewerId,
        body: body,
        parentId: parentId,
      );
      return true;
    } on Failure catch (f) {
      _emitError(f.displayReason);
      return false;
    } finally {
      if (!isClosed) {
        emit(state.copyWith(sending: false));
      }
    }
  }

  void _emitError(ValidationReason reason) {
    if (!isClosed) {
      emit(state.copyWith(error: () => reason));
    }
  }

  /// Clears the error after it was shown.
  void errorShown() => emit(state.copyWith(error: () => null));

  /// Deletes the viewer's own post; true when it was deleted.
  Future<bool> deletePost() async {
    try {
      await _feed.deletePost(postId: postId, userId: viewerId);
      return true;
    } on Failure catch (f) {
      _emitError(f.displayReason);
      return false;
    }
  }

  /// Deletes the viewer's own comment.
  Future<void> deleteComment(String commentId) async {
    try {
      await _feed.deleteComment(commentId: commentId, userId: viewerId);
    } on Failure catch (f) {
      _emitError(f.displayReason);
    }
  }

  @override
  Future<void> close() async {
    await _postSub?.cancel();
    await _commentsSub?.cancel();
    return super.close();
  }
}
