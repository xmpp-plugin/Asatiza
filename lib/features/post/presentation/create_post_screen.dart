import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/errors/failures.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/services/image_compressor.dart';
import '../../../core/services/image_picker_service.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_chip.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/back_header.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/photo_source_sheet.dart';
import '../../../core/widgets/section_label.dart';
import '../../../data/models/enums/post_tag.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/media_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../bloc/create_post_cubit.dart';
import '../bloc/create_post_state.dart';
import '../logic/post_rules.dart';

/// 10 Create post: text (max 1,500) and / or one photo, one required tag
/// (preset or custom) and the content-policy note. With [editPostId] it
/// edits that own post (PHASE_015): filled in, button Save.
class CreatePostScreen extends StatelessWidget {
  const CreatePostScreen({super.key, this.editPostId});

  /// The own post to edit; null for a new post.
  final String? editPostId;

  @override
  Widget build(BuildContext context) {
    final user = context.read<SessionCubit>().state.user!;
    return BlocProvider<CreatePostCubit>(
      create: (context) => CreatePostCubit(
        context.read<FeedRepository>(),
        authorId: user.id,
        media: context.read<MediaRepository>(),
        picker: context.read<ImagePickerService>(),
        compressor: context.read<ImageCompressor>(),
        editPostId: editPostId,
      ),
      child: _CreatePostView(user: user),
    );
  }
}

class _CreatePostView extends StatefulWidget {
  const _CreatePostView({required this.user});

  final Profile user;

  @override
  State<_CreatePostView> createState() => _CreatePostViewState();
}

class _CreatePostViewState extends State<_CreatePostView> {
  final TextEditingController _body = TextEditingController();
  final TextEditingController _customTag = TextEditingController();

  @override
  void dispose() {
    _body.dispose();
    _customTag.dispose();
    super.dispose();
  }

  void _close(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(AppRoutes.home);

  /// The message for a rule or general failure, or null for none.
  String? _errorText(CreatePostState state, AppLocalizations l10n) =>
      switch (state.failure) {
        null =>
          // Prompt once a tag is chosen (or when editing) but neither text
          // nor a photo is there.
          state.isEmpty && (state.tag != null || state.isEdit)
              ? l10n.postEmptyError
              : null,
        ValidationReason.postEmpty => l10n.postEmptyError,
        ValidationReason.customTagInvalid => l10n.customTagInvalidError,
        ValidationReason.dailyPostLimit => l10n.dailyPostLimitError,
        ValidationReason.network => l10n.errorNoConnection,
        _ => l10n.errorSomethingWentWrong,
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<CreatePostCubit>();
    final count = NumberFormat.decimalPattern(l10n.localeName);
    final user = widget.user;

    return BlocConsumer<CreatePostCubit, CreatePostState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == CreatePostStatus.posted) {
          _close(context);
        } else if (state.status == CreatePostStatus.editing &&
            state.isEdit &&
            _body.text.isEmpty &&
            _customTag.text.isEmpty) {
          // Edit mode: the post was read; fill the fields once.
          _body.text = state.body;
          _customTag.text = state.customTag;
        }
      },
      builder: (context, state) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              BackHeader(
                title: state.isEdit ? l10n.editPostTitle : l10n.newPostTitle,
                useClose: true,
                onBack: () => _close(context),
                trailing: <Widget>[
                  AppButton(
                    label: state.isEdit ? l10n.saveAction : l10n.postAction,
                    size: AppButtonSize.small,
                    expand: false,
                    loading: state.status == CreatePostStatus.posting,
                    onPressed: state.canPost ? cubit.submit : null,
                  ),
                ],
              ),
              if (state.status == CreatePostStatus.loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.status == CreatePostStatus.loadFailed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.space6),
                    child: Center(
                      child: EmptyStateView(
                        icon: AppIcon.bookOpen,
                        title: l10n.postLoadFailedTitle,
                        message: l10n.postLoadFailedMessage,
                        actionLabel: l10n.retryAction,
                        onAction: cubit.retryLoad,
                      ),
                    ),
                  ),
                )
              else ...<Widget>[
                Expanded(
                  child: CustomScrollView(
                    slivers: <Widget>[
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.fromSTEB(
                            AppSpacing.space4,
                            AppSpacing.space2,
                            AppSpacing.space4,
                            AppSpacing.space3,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  AppAvatar(profile: user, size: 40),
                                  const SizedBox(width: AppSpacing.gap10),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        user.fullName,
                                        style: AppTextStyles.nameMd.copyWith(
                                          color: colors.ink,
                                        ),
                                      ),
                                      Text(
                                        l10n.postingToEveryone,
                                        style: AppTextStyles.caption.copyWith(
                                          fontWeight: FontWeight.w400,
                                          color: colors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.space4),
                              SizedBox(
                                height: 150,
                                child: TextField(
                                  controller: _body,
                                  onChanged: cubit.bodyChanged,
                                  autofocus: !state.isEdit,
                                  maxLines: null,
                                  expands: true,
                                  maxLength: PostRules.maxLength,
                                  textAlignVertical: TextAlignVertical.top,
                                  cursorColor: colors.brand600,
                                  style: AppTextStyles.composer.copyWith(
                                    color: colors.ink,
                                  ),
                                  decoration: InputDecoration(
                                    isCollapsed: true,
                                    border: InputBorder.none,
                                    counterText: '',
                                    hintText: l10n.postPlaceholder,
                                    hintStyle: AppTextStyles.composer.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                                ),
                              ),
                              if (state.hasPhoto) ...<Widget>[
                                const SizedBox(height: AppSpacing.space4),
                                Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: SizedBox(
                                    width: 140,
                                    height: 110,
                                    child: Stack(
                                      children: <Widget>[
                                        Positioned.fill(
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.md,
                                            ),
                                            child: ColoredBox(
                                              color: colors.gold100,
                                              child: state.photoPreview != null
                                                  ? Image.memory(
                                                      state.photoPreview!,
                                                      fit: BoxFit.cover,
                                                      semanticLabel:
                                                          l10n.postPhotoLabel,
                                                      errorBuilder: (_, _, _) =>
                                                          const SizedBox.shrink(),
                                                    )
                                                  // Edit mode: the saved photo.
                                                  : state.photoUrl != null
                                                  ? Image.network(
                                                      state.photoUrl!,
                                                      fit: BoxFit.cover,
                                                      semanticLabel:
                                                          l10n.postPhotoLabel,
                                                      errorBuilder: (_, _, _) =>
                                                          const SizedBox.shrink(),
                                                    )
                                                  : const SizedBox.shrink(),
                                            ),
                                          ),
                                        ),
                                        PositionedDirectional(
                                          top: AppSpacing.gap6,
                                          end: AppSpacing.gap6,
                                          child: Material(
                                            color: colors.ink.withValues(
                                              alpha: 0.7,
                                            ),
                                            shape: const CircleBorder(),
                                            child: InkWell(
                                              onTap: cubit.photoRemoved,
                                              customBorder:
                                                  const CircleBorder(),
                                              child: SizedBox(
                                                width: 28,
                                                height: 28,
                                                child: Center(
                                                  child: AppIcon(
                                                    AppIcon.close,
                                                    size: 16,
                                                    strokeWidth: 2.4,
                                                    color: colors.surface000,
                                                    semanticLabel:
                                                        l10n.removePhotoAction,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (_errorText(state, l10n) case final error?)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: AppSpacing.space2,
                                  ),
                                  child: Text(
                                    error,
                                    style: AppTextStyles.helper.copyWith(
                                      color: colors.danger,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: AppSpacing.space4),
                              SectionLabel(
                                l10n.chooseTagLabel,
                                trailing: l10n.requiredLabel,
                              ),
                              const SizedBox(height: AppSpacing.gap10),
                              Wrap(
                                spacing: AppSpacing.space2,
                                runSpacing: AppSpacing.space2,
                                children: <Widget>[
                                  for (final tag in PostTag.presets)
                                    AppChip(
                                      label: tag.label(l10n),
                                      selected: state.tag == tag,
                                      onTap: () => cubit.tagSelected(tag),
                                    ),
                                  AppChip(
                                    label: l10n.customTagAction,
                                    selected: state.tag == PostTag.custom,
                                    onTap: () =>
                                        cubit.customTagChanged(_customTag.text),
                                  ),
                                ],
                              ),
                              if (state.tag == PostTag.custom) ...<Widget>[
                                const SizedBox(height: AppSpacing.space3),
                                AppTextField(
                                  label: l10n.customTagLabel,
                                  controller: _customTag,
                                  onChanged: cubit.customTagChanged,
                                  maxLength: PostRules.customTagMaxLength,
                                  textInputAction: TextInputAction.done,
                                  helper: l10n.customTagHelper,
                                  errorText:
                                      state.customTag.trim().isNotEmpty &&
                                          state.customTagInvalid
                                      ? l10n.customTagInvalidError
                                      : null,
                                ),
                              ],
                              const Spacer(),
                              const SizedBox(height: AppSpacing.space4),
                              Container(
                                padding: const EdgeInsetsDirectional.symmetric(
                                  horizontal: AppSpacing.gap14,
                                  vertical: AppSpacing.space3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface200,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    AppIcon(
                                      AppIcon.shield,
                                      size: 18,
                                      color: colors.inkMuted,
                                    ),
                                    const SizedBox(width: AppSpacing.gap10),
                                    Expanded(
                                      child: Text(
                                        l10n.contentPolicyNote,
                                        style: AppTextStyles.helper.copyWith(
                                          color: colors.inkMuted,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface000,
                    border: Border(top: BorderSide(color: colors.line)),
                  ),
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.only(bottom: AppSpacing.space3),
                    child: Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(
                        AppSpacing.space3,
                        AppSpacing.space2,
                        AppSpacing.space3,
                        AppSpacing.space3,
                      ),
                      child: Row(
                        children: <Widget>[
                          TextButton.icon(
                            onPressed: state.hasPhoto || state.uploadingPhoto
                                ? null
                                : () async {
                                    final source = await PhotoSourceSheet.show(
                                      context,
                                    );
                                    if (source != null) {
                                      await cubit.photoPicked(source);
                                    }
                                  },
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              foregroundColor: colors.brand700,
                              textStyle: AppTextStyles.label,
                            ),
                            icon: AppIcon(
                              AppIcon.image,
                              size: 22,
                              color: state.hasPhoto
                                  ? colors.inkMuted
                                  : colors.brand700,
                            ),
                            label: Text(l10n.photoAction),
                          ),
                          const Spacer(),
                          Text(
                            l10n.postCounter(
                              count.format(state.length),
                              count.format(PostRules.maxLength),
                            ),
                            style: AppTextStyles.helper.copyWith(
                              color: state.length > PostRules.maxLength
                                  ? colors.danger
                                  : colors.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
