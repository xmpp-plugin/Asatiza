import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/enums/subject.dart';
import '../../../data/models/post.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/discover_repository.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../logic/daily_shuffle.dart';
import '../logic/student_filter.dart';
import '../logic/teacher_filter.dart';
import 'search_state.dart';

/// Searches people (through the list filters) and posts (body and tag, on
/// the server).
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(
    this._discover,
    this._feed,
    this._profiles, {
    required this.viewerId,
    required this.showTeachers,
    required String Function(Subject) subjectLabel,
    DateTime? today,
  }) : _subjectLabel = subjectLabel,
       _order = DailyShuffle(viewerId: viewerId, day: today ?? DateTime.now()),
       super(const SearchState()) {
    final people = showTeachers
        ? _discover.watchTeachers(viewerId: viewerId)
        : _discover.watchStudents(viewerId: viewerId);
    _peopleSub = people.listen((list) {
      _allPeople = _order.apply(list);
      _rebuild();
    }, onError: (Object _) {});
  }

  final DiscoverRepository _discover;
  final FeedRepository _feed;
  final ProfileRepository _profiles;
  final String viewerId;
  final bool showTeachers;
  final String Function(Subject) _subjectLabel;
  final DailyShuffle _order;

  StreamSubscription<List<Profile>>? _peopleSub;
  List<Profile> _allPeople = const <Profile>[];

  void queryChanged(String query) {
    emit(state.copyWith(query: query));
    _rebuild();
  }

  void tabChanged(SearchTab tab) => emit(state.copyWith(tab: tab));

  Future<void> _rebuild() async {
    final q = state.query.trim();
    if (q.isEmpty) {
      emit(state.copyWith(people: const <Profile>[], posts: const <Post>[]));
      return;
    }
    final people = showTeachers
        ? TeacherFilter(query: q).apply(_allPeople, _subjectLabel)
        : StudentFilter(query: q).apply(_allPeople, _subjectLabel);
    // Posts are searched on the server (PHASE_010).
    List<Post> posts;
    try {
      posts = await _feed.searchPosts(query: q, viewerId: viewerId);
    } on Failure {
      posts = const <Post>[];
    }
    final missing = posts
        .map((p) => p.authorId)
        .where((id) => !state.authors.containsKey(id))
        .toSet();
    var loaded = const <Profile>[];
    if (missing.isNotEmpty) {
      try {
        loaded = await _profiles.getProfiles(missing);
      } on Failure {
        // Posts without a loaded author are left out.
      }
    }
    if (!isClosed && state.query.trim() == q) {
      // Merged into the current authors after the awaits (PHASE_010 fix).
      final authors = <String, Profile>{
        ...state.authors,
        for (final p in loaded) p.id: p,
      };
      emit(
        state.copyWith(
          people: people,
          posts: posts.where((p) => authors.containsKey(p.authorId)).toList(),
          authors: authors,
        ),
      );
    }
  }

  /// Searches again with the current query (after an own post was edited,
  /// PHASE_015).
  Future<void> refresh() => _rebuild();

  /// Deletes the viewer's own post and searches again (PHASE_015). Returns
  /// false when it failed.
  Future<bool> deletePost(String postId) async {
    try {
      await _feed.deletePost(postId: postId, userId: viewerId);
    } on Failure {
      return false;
    }
    await _rebuild();
    return true;
  }

  Future<void> toggleLike(String postId) async {
    try {
      await _feed.toggleLike(postId: postId, userId: viewerId);
    } on Failure {
      // The post disappeared; the stream already reflects it.
    }
  }

  @override
  Future<void> close() async {
    await _peopleSub?.cancel();
    return super.close();
  }
}
