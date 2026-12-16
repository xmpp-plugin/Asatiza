import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failures.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/back_header.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/post_card.dart';
import '../../../core/widgets/post_card_skeleton.dart';
import '../../../core/widgets/post_options_sheet.dart';
import '../../../data/models/post.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../bloc/my_posts_cubit.dart';
import '../bloc/my_posts_state.dart';

/// My posts (PHASE_014): all of the signed-in user's posts, newest first,
/// with the same card as Home. Opened from the menu drawer.
class MyPostsScreen extends StatelessWidget {
  const MyPostsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.select<SessionCubit, Profile?>((c) => c.state.user);
    if (user == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<MyPostsCubit>(
      create: (context) =>
          MyPostsCubit(context.read<FeedRepository>(), viewerId: user.id),
      child: _MyPostsView(user: user),
    );
  }
}

class _MyPostsView extends StatelessWidget {
  const _MyPostsView({required this.user});

  final Profile user;

  Future<void> _delete(BuildContext context, Post post) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<MyPostsCubit>();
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).extension<AppColors>()!;
    return Scaffold(
      backgroundColor: colors.surface100,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            BackHeader(title: l10n.myPostsLabel),
            Expanded(
              child: BlocBuilder<MyPostsCubit, MyPostsState>(
                builder: (context, state) {
                  final cubit = context.read<MyPostsCubit>();
                  if (state.loading) {
                    return ListView(
                      padding: const EdgeInsets.all(AppSpacing.space4),
                      children: const <Widget>[
                        PostCardSkeleton(),
                        SizedBox(height: AppSpacing.space3),
                        PostCardSkeleton(),
                      ],
                    );
                  }
                  if (state.loadError != null && state.posts.isEmpty) {
                    return EmptyStateView(
                      icon: AppIcon.document,
                      title: l10n.myPostsLabel,
                      message: state.loadError == ValidationReason.network
                          ? l10n.errorNoConnection
                          : l10n.errorSomethingWentWrong,
                      actionLabel: l10n.retryAction,
                      onAction: cubit.retry,
                    );
                  }
                  if (state.posts.isEmpty) {
                    return EmptyStateView(
                      icon: AppIcon.document,
                      title: l10n.myPostsLabel,
                      message: l10n.noPostsYet,
                      actionLabel: l10n.createPostAction,
                      onAction: () => context.push(AppRoutes.createPost),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(AppSpacing.space4),
                    itemCount: state.posts.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.space3),
                    itemBuilder: (context, i) {
                      final post = state.posts[i];
                      return PostCard(
                        key: ValueKey<String>(post.id),
                        post: post,
                        author: user,
                        onOpen: () => context.push(AppRoutes.post(post.id)),
                        onLike: () => cubit.toggleLike(post.id),
                        onComment: () => context.push(AppRoutes.post(post.id)),
                        // Own posts only: Edit / Delete (PHASE_015).
                        onMore: () => PostOptionsSheet.show(
                          context,
                          isOwn: true,
                          onEdit: () =>
                              context.push(AppRoutes.editPost(post.id)),
                          onDelete: () => _delete(context, post),
                          onViewProfile: () =>
                              context.push(AppRoutes.myProfile),
                          onReport: () {},
                        ),
                        onAuthorTap: () => context.push(AppRoutes.myProfile),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
