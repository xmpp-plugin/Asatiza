import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/failures.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/back_header.dart';
import '../../../core/widgets/post_card.dart';
import '../../../core/widgets/post_card_skeleton.dart';
import '../../../core/widgets/post_options_sheet.dart';
import '../../../core/widgets/section_label.dart';
import '../../../data/models/comment.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../safety/presentation/report_sheet.dart';
import '../bloc/post_detail_cubit.dart';
import '../bloc/post_detail_state.dart';
import 'widgets/comment_composer.dart';
import 'widgets/comment_tile.dart';

/// 09 Post detail: the full post, its comments and the comment composer.
class PostDetailScreen extends StatelessWidget {
  const PostDetailScreen({required this.postId, super.key});

  final String postId;

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user!;
    return BlocProvider<PostDetailCubit>(
      create: (context) => PostDetailCubit(
        context.read<FeedRepository>(),
        context.read<ProfileRepository>(),
        postId: postId,
        viewerId: user.id,
      ),
      child: _PostDetailView(user: user),
    );
  }
}

class _PostDetailView extends StatefulWidget {
  const _PostDetailView({required this.user});

  final Profile user;

  @override
  State<_PostDetailView> createState() => _PostDetailViewState();
}

class _PostDetailViewState extends State<_PostDetailView> {
  final TextEditingController _comment = TextEditingController();
  final FocusNode _focus = FocusNode();

  /// The top-level comment a reply goes to, and its author's name.
  String? _replyToId;
  String? _replyToName;

  @override
  void initState() {
    super.initState();
    _comment.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _comment.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(AppRoutes.home);

  Future<void> _report(PostDetailState state) async {
    final sent = await ReportSheet.show(
      context,
      post: state.post!,
      author: state.author!,
      reporterId: widget.user.id,
    );
    if (sent && mounted) {
      _leave();
    }
  }

  /// Own post → My profile; someone else's → their profile.
  void _openAuthor(PostDetailState state) => context.push(
    state.post!.authorId == widget.user.id
        ? AppRoutes.myProfile
        : AppRoutes.profile(state.post!.authorId),
  );

  /// The ⋯ menu (PHASE_015), from the header and from the card.
  Future<void> _options(PostDetailState state) => PostOptionsSheet.show(
    context,
    isOwn: state.post!.authorId == widget.user.id,
    onEdit: () => context.push(AppRoutes.editPost(state.post!.id)),
    onDelete: _deletePost,
    onViewProfile: () => _openAuthor(state),
    onReport: () => _report(state),
  );

  Future<void> _deletePost() async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<PostDetailCubit>();
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.deletePostTitle,
      message: l10n.deletePostMessage,
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
      danger: true,
    );
    if (confirmed && await cubit.deletePost() && mounted) {
      _leave();
    }
  }

  Future<void> _deleteComment(String commentId) async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<PostDetailCubit>();
    final confirmed = await ConfirmSheet.show(
      context,
      title: l10n.deleteCommentTitle,
      message: l10n.deleteCommentMessage,
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
      danger: true,
    );
    if (confirmed) {
      await cubit.deleteComment(commentId);
    }
  }

  Future<void> _reportComment(PostDetailState state, String commentId) =>
      ReportSheet.show(
        context,
        post: state.post!,
        author:
            state.people[state.comments
                .firstWhere((c) => c.id == commentId)
                .authorId]!,
        reporterId: widget.user.id,
        commentId: commentId,
      );

  String _errorText(ValidationReason reason, AppLocalizations l10n) =>
      switch (reason) {
        ValidationReason.dailyCommentLimit => l10n.dailyCommentLimitError,
        ValidationReason.network => l10n.errorNoConnection,
        _ => l10n.errorSomethingWentWrong,
      };

  Future<void> _send() async {
    final ok = await context.read<PostDetailCubit>().addComment(
      _comment.text,
      parentId: _replyToId,
    );
    if (ok) {
      _comment.clear();
      _focus.unfocus();
      _cancelReply();
    }
  }

  /// Replies under [comment] (a reply to a reply goes to its top-level
  /// comment: one level).
  void _reply(Comment comment, Profile author) {
    setState(() {
      _replyToId = comment.parentId ?? comment.id;
      _replyToName = author.fullName;
    });
    _comment.text = '@${author.fullName} ';
    _comment.selection = TextSelection.collapsed(offset: _comment.text.length);
    _focus.requestFocus();
  }

  void _cancelReply() {
    if (_replyToId != null) {
      setState(() {
        _replyToId = null;
        _replyToName = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return BlocConsumer<PostDetailCubit, PostDetailState>(
      listenWhen: (a, b) =>
          (a.status != b.status && b.status == PostDetailStatus.notFound) ||
          (b.error != null && a.error != b.error),
      listener: (context, state) {
        final error = state.error;
        if (error != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(_errorText(error, l10n))));
          context.read<PostDetailCubit>().errorShown();
          return;
        }
        _leave();
      },
      builder: (context, state) {
        final cubit = context.read<PostDetailCubit>();
        final post = state.post;
        final author = state.author;
        final isOwn = post?.authorId == widget.user.id;
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: Column(
              children: <Widget>[
                BackHeader(
                  title: l10n.postTitle,
                  onBack: _leave,
                  trailing: <Widget>[
                    if (post != null && author != null)
                      IconButton(
                        onPressed: () => _options(state),
                        tooltip: l10n.postOptionsAction,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 44,
                          height: 44,
                        ),
                        icon: AppIcon(
                          AppIcon.more,
                          size: 22,
                          color: colors.ink,
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: state.status == PostDetailStatus.error
                      ? Padding(
                          padding: const EdgeInsets.all(AppSpacing.space6),
                          child: Center(
                            child: EmptyStateView(
                              icon: AppIcon.bookOpen,
                              title: l10n.postLoadFailedTitle,
                              message: l10n.postLoadFailedMessage,
                              actionLabel: l10n.retryAction,
                              onAction: cubit.retry,
                            ),
                          ),
                        )
                      : post == null || author == null
                      ? ListView(
                          padding: const EdgeInsets.all(AppSpacing.space4),
                          children: const <Widget>[PostCardSkeleton()],
                        )
                      : ListView(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            AppSpacing.space4,
                            AppSpacing.space1,
                            AppSpacing.space4,
                            AppSpacing.space3,
                          ),
                          children: <Widget>[
                            PostCard(
                              post: post,
                              author: author,
                              clampText: false,
                              onLike: cubit.toggleLike,
                              onComment: _focus.requestFocus,
                              onReport: isOwn ? null : () => _report(state),
                              onMore: () => _options(state),
                              onAuthorTap: () => _openAuthor(state),
                            ),
                            const SizedBox(height: AppSpacing.gap14),
                            SectionLabel(
                              l10n.commentsHeading(state.comments.length),
                            ),
                            for (final comment in state.threaded)
                              if (state.people[comment.authorId] !=
                                  null) ...<Widget>[
                                const SizedBox(height: AppSpacing.gap14),
                                CommentTile(
                                  comment: comment,
                                  author: state.people[comment.authorId]!,
                                  onLike: () =>
                                      cubit.toggleCommentLike(comment.id),
                                  indent: comment.isReply,
                                  onReply: () => _reply(
                                    comment,
                                    state.people[comment.authorId]!,
                                  ),
                                  onDelete: comment.authorId == widget.user.id
                                      ? () => _deleteComment(comment.id)
                                      : null,
                                  onReport: comment.authorId == widget.user.id
                                      ? null
                                      : () => _reportComment(state, comment.id),
                                ),
                              ],
                          ],
                        ),
                ),
                if (_replyToName != null)
                  Container(
                    width: double.infinity,
                    color: colors.surface100,
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      AppSpacing.space4,
                      AppSpacing.space2,
                      AppSpacing.space2,
                      AppSpacing.space2,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            l10n.replyingToLabel(_replyToName!),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: colors.inkMuted,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            _cancelReply();
                            _comment.clear();
                          },
                          child: Text(l10n.cancelAction),
                        ),
                      ],
                    ),
                  ),
                CommentComposer(
                  user: widget.user,
                  controller: _comment,
                  focusNode: _focus,
                  onSend: _comment.text.trim().isEmpty || state.sending
                      ? null
                      : _send,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
