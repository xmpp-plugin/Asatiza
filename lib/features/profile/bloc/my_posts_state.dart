import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/post.dart';

/// My posts screen (PHASE_014): the signed-in user's own posts.
class MyPostsState extends Equatable {
  const MyPostsState({
    this.loading = true,
    this.posts = const <Post>[],
    this.loadError,
  });

  /// True until the first list (or an error) arrives.
  final bool loading;

  /// Own posts, newest first.
  final List<Post> posts;

  /// Set when the posts could not be loaded (`network` / `unexpected`).
  final ValidationReason? loadError;

  MyPostsState copyWith({
    bool? loading,
    List<Post>? posts,
    ValidationReason? loadError,
    bool clearError = false,
  }) {
    return MyPostsState(
      loading: loading ?? this.loading,
      posts: posts ?? this.posts,
      loadError: clearError ? null : loadError ?? this.loadError,
    );
  }

  @override
  List<Object?> get props => <Object?>[loading, posts, loadError];
}
