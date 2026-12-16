import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../core/services/image_compressor.dart';
import '../../../core/services/image_picker_service.dart';
import '../../../core/services/image_source_kind.dart';
import '../../../data/models/enums/media_bucket.dart';
import '../../../data/models/enums/post_tag.dart';
import '../../../data/repositories/feed_repository.dart';
import '../../../data/repositories/media_repository.dart';
import '../logic/post_rules.dart';
import 'create_post_state.dart';

/// New post, or edit of an own post when [editPostId] is given (PHASE_015):
/// text (max 1,500) and / or one photo (picked, compressed with
/// `ImageCompressor.compressPhoto`, uploaded to `post-images`), one required
/// tag (preset or custom). A newly uploaded photo that is not saved is
/// removed again; an edited post's old photo is removed only after a
/// successful save that replaced or removed it.
class CreatePostCubit extends Cubit<CreatePostState> {
  CreatePostCubit(
    this._feed, {
    required this.authorId,
    required MediaRepository media,
    required ImagePickerService picker,
    required ImageCompressor compressor,
    this.editPostId,
  }) : _media = media,
       _picker = picker,
       _compressor = compressor,
       super(
         editPostId == null
             ? const CreatePostState()
             : const CreatePostState(
                 isEdit: true,
                 status: CreatePostStatus.loading,
               ),
       ) {
    if (editPostId != null) {
      unawaited(_load());
    }
  }

  final FeedRepository _feed;
  final MediaRepository _media;
  final ImagePickerService _picker;
  final ImageCompressor _compressor;
  final String authorId;

  /// The post being edited; null for a new post.
  final String? editPostId;

  /// The edited post's saved photo path (deleted only after a save).
  String? _savedPhoto;

  /// Reads the post being edited once; only its author may edit it.
  Future<void> _load() async {
    emit(state.copyWith(status: CreatePostStatus.loading, clearFailure: true));
    try {
      final post = await _feed
          .watchPost(postId: editPostId!, viewerId: authorId)
          .first;
      if (isClosed) {
        return;
      }
      if (post.authorId != authorId) {
        throw const NotFoundFailure();
      }
      _savedPhoto = post.imagePath;
      emit(
        state.copyWith(
          body: post.body,
          tag: post.tag,
          customTag: post.customTag ?? '',
          photoPath: () => post.imagePath,
          photoPreview: () => null,
          photoUrl: () => post.imageUrl,
          status: CreatePostStatus.editing,
        ),
      );
    } on Failure catch (f) {
      if (!isClosed) {
        emit(
          state.copyWith(
            status: CreatePostStatus.loadFailed,
            failure: f.displayReason,
          ),
        );
      }
    }
  }

  /// Tries reading the edited post again.
  Future<void> retryLoad() => _load();

  void bodyChanged(String value) =>
      emit(state.copyWith(body: value, clearFailure: true));
  void tagSelected(PostTag tag) =>
      emit(state.copyWith(tag: tag, clearFailure: true));
  void customTagChanged(String value) => emit(
    state.copyWith(
      tag: PostTag.custom,
      customTag: value,
      clearFailure: true,
    ),
  );

  /// Takes or chooses a photo, compresses and uploads it.
  Future<void> photoPicked(ImageSourceKind source) async {
    if (state.uploadingPhoto) {
      return;
    }
    try {
      final picked = await _picker.pickImage(source);
      if (picked == null || isClosed) {
        return;
      }
      emit(state.copyWith(uploadingPhoto: true, clearFailure: true));
      final jpeg = await _compressor.compressPhoto(picked);
      final path = await _media.uploadPostImage(authorId, jpeg);
      if (isClosed) {
        unawaited(_deleteQuietly(path));
        return;
      }
      final previous = state.photoPath;
      emit(
        state.copyWith(
          photoPath: () => path,
          photoPreview: () => jpeg,
          photoUrl: () => null,
          uploadingPhoto: false,
        ),
      );
      if (previous != null && previous != _savedPhoto) {
        unawaited(_deleteQuietly(previous));
      }
    } on Failure catch (f) {
      if (!isClosed) {
        emit(state.copyWith(uploadingPhoto: false, failure: f.displayReason));
      }
    }
  }

  void photoRemoved() {
    final path = state.photoPath;
    emit(
      state.copyWith(
        photoPath: () => null,
        photoPreview: () => null,
        photoUrl: () => null,
        clearFailure: true,
      ),
    );
    if (path != null && path != _savedPhoto) {
      unawaited(_deleteQuietly(path));
    }
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      await _media.deleteFiles(MediaBucket.postImages, <String>[path]);
    } on Failure {
      // Left as an orphan in Storage (recorded limitation).
    }
  }

  Future<void> submit() async {
    if (!state.canPost) {
      return;
    }
    emit(state.copyWith(status: CreatePostStatus.posting, clearFailure: true));
    final customTag = state.tag == PostTag.custom
        ? PostRules.normalizeCustomTag(state.customTag)
        : null;
    try {
      final postId = editPostId;
      if (postId == null) {
        await _feed.createPost(
          authorId: authorId,
          body: state.body,
          tag: state.tag,
          imagePath: state.photoPath,
          customTag: customTag,
        );
      } else {
        await _feed.updatePost(
          postId: postId,
          userId: authorId,
          body: state.body,
          tag: state.tag,
          imagePath: state.photoPath,
          customTag: customTag,
        );
        final old = _savedPhoto;
        if (old != null && old != state.photoPath) {
          unawaited(_deleteQuietly(old));
        }
        _savedPhoto = state.photoPath;
      }
      emit(state.copyWith(status: CreatePostStatus.posted));
    } on ValidationFailure catch (f) {
      emit(state.copyWith(status: CreatePostStatus.editing, failure: f.reason));
    } on Failure catch (f) {
      emit(
        state.copyWith(
          status: CreatePostStatus.editing,
          failure: f.displayReason,
        ),
      );
    }
  }

  @override
  Future<void> close() async {
    final path = state.photoPath;
    if (path != null &&
        path != _savedPhoto &&
        state.status != CreatePostStatus.posted) {
      unawaited(_deleteQuietly(path));
    }
    return super.close();
  }
}
