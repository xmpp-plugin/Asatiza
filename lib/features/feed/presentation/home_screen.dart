import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/session/session_state.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/main_tab_bar.dart';
import '../../../core/widgets/post_card.dart';
import '../../../core/widgets/post_card_skeleton.dart';
import '../../../core/widgets/post_options_sheet.dart';
import '../../../data/models/post.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/block_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../safety/presentation/report_sheet.dart';
import '../bloc/feed_cubit.dart';
import '../bloc/feed_state.dart';

/// 08 Home: the main-tab bar (avatar → menu, search pill → search screen,
/// My connections) and the feed (connections first, then everyone, newest
/// first).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select<SessionCubit, Profile?>((c) => c.state.user);
    if (user == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<FeedCubit>(
      key: ValueKey<String>(user.id),
      create: (context) => FeedCubit(
        context.read<FeedRepository>(),
        context.read<ProfileRepository>(),
        context.read<BlockRepository>(),
        viewerId: user.id,
      ),
      child: const _HomeView(),
    );
  }
}

class _HomeView extends StatelessWidget {
  const _HomeView();

  Future<void> _report(
    BuildContext context,
    Post post,
    Profile author,
    Profile user,
  ) => ReportSheet.show(
    context,
    post: post,
    author: author,
    reporterId: user.id,
  );

  Future<void> _deleteOwn(BuildContext context, Post post) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<FeedCubit>();
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.deletePostTitle,
      message: l10n.deletePostMessage,
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
      danger: true,
    );
    if (confirmed) {
      await cubit.deletePost(post.id);
    }
  }

  /// Own post → My profile; someone else's → their profile.
  void _openAuthor(BuildContext context, Post post, Profile user) =>
      context.push(
        post.authorId == user.id
            ? AppRoutes.myProfile
            : AppRoutes.profile(post.authorId),
      );

  /// The ⋯ menu (PHASE_015).
  Future<void> _options(
    BuildContext context,
    Post post,
    Profile author,
    Profile user,
  ) => PostOptionsSheet.show(
    context,
    isOwn: post.authorId == user.id,
    onEdit: () => context.push(AppRoutes.editPost(post.id)),
    onDelete: () => _deleteOwn(context, post),
    onViewProfile: () => _openAuthor(context, post, user),
    onReport: () => _report(context, post, author, user),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<SessionCubit, SessionState>(
      builder: (context, session) {
        final user = session.user!;
        return SafeArea(
          child: Column(
            children: <Widget>[
              MainTabBar(
                placeholder: l10n.searchPlaceholder,
                onSearchTap: () => context.push(AppRoutes.search),
                actionIcon: AppIcon.people,
                actionLabel: l10n.connectionsTitle,
                onAction: () => context.push(AppRoutes.connections),
              ),
              Expanded(
                child: BlocBuilder<FeedCubit, FeedState>(
                  builder: (context, state) {
                    final cubit = context.read<FeedCubit>();
                    final posts = state.visiblePosts;
                    final children = <Widget>[
                      if (state.status == FeedStatus.loading) ...const <Widget>[
                        PostCardSkeleton(),
                        PostCardSkeleton(),
                      ] else if (posts.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: AppSpacing.space8,
                          ),
                          child: EmptyStateView(
                            icon: AppIcon.bookOpen,
                            title: l10n.emptyFeedTitle,
                            message: l10n.emptyFeedMessage,
                            actionLabel: l10n.findTeachersAction,
                            onAction: () => context.go(AppRoutes.teachers),
                          ),
                        )
                      else
                        for (final post in posts)
                          PostCard(
                            key: ValueKey<String>(post.id),
                            post: post,
                            author: state.authors[post.authorId]!,
                            onOpen: () => context.push(AppRoutes.post(post.id)),
                            onLike: () => cubit.toggleLike(post.id),
                            onComment: () =>
                                context.push(AppRoutes.post(post.id)),
                            onReport: post.authorId == user.id
                                ? null
                                : () => _report(
                                    context,
                                    post,
                                    state.authors[post.authorId]!,
                                    user,
                                  ),
                            onMore: () => _options(
                              context,
                              post,
                              state.authors[post.authorId]!,
                              user,
                            ),
                            onAuthorTap: () => _openAuthor(context, post, user),
                          ),
                    ];
                    if (state.canLoadMore && posts.isNotEmpty) {
                      children.add(
                        const Padding(
                          padding: EdgeInsets.all(AppSpacing.space4),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: cubit.refresh,
                      child: NotificationListener<ScrollNotification>(
                        // Next page when the end is near (PHASE_010).
                        onNotification: (n) {
                          if (n.metrics.extentAfter < 600) {
                            unawaited(cubit.loadMore());
                          }
                          return false;
                        },
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            AppSpacing.space4,
                            AppSpacing.space1,
                            AppSpacing.space4,
                            AppSpacing.space4,
                          ),
                          itemCount: children.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.space3),
                          itemBuilder: (_, i) => children[i],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
