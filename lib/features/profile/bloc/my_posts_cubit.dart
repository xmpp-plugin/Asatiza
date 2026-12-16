import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/post.dart';
import '../../../data/repositories/feed_repository.dart';
import 'my_posts_state.dart';

/// The signed-in user's own posts for the My posts screen (PHASE_014):
/// live list, like and delete.
class MyPostsCubit extends Cubit<MyPostsState> {
  MyPostsCubit(this._feed, {required this.viewerId})
    : super(const MyPostsState()) {
    _listen();
  }

  final FeedRepository _feed;
  final String viewerId;
  StreamSubscription<List<Post>>? _postsSub;

  void _emit(MyPostsState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  void _listen() {
    _postsSub = _feed
        .watchPostsBy(authorId: viewerId, viewerId: viewerId)
        .listen(
          (posts) => _emit(
            state.copyWith(loading: false, posts: posts, clearError: true),
          ),
          onError: (Object e) => _emit(
            state.copyWith(
              loading: false,
              loadError: e is Failure
                  ? e.displayReason
                  : ValidationReason.unexpected,
            ),
          ),
        );
  }

  /// Listens again after a load error.
  Future<void> retry() async {
    await _postsSub?.cancel();
    _emit(state.copyWith(loading: true, clearError: true));
    _listen();
  }

  Future<void> toggleLike(String postId) async {
    try {
      await _feed.toggleLike(postId: postId, userId: viewerId);
    } on Failure {
      // The post disappeared; the stream already reflects it.
    }
  }

  /// True when the post was deleted; the stream drops it from the list.
  Future<bool> deletePost(String postId) async {
    try {
      await _feed.deletePost(postId: postId, userId: viewerId);
      return true;
    } on Failure {
      return false;
    }
  }

  @override
  Future<void> close() async {
    await _postsSub?.cancel();
    return super.close();
  }
}
