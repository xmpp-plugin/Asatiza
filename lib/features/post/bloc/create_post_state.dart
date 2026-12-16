import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/enums/post_tag.dart';
import '../logic/post_rules.dart';

/// [loading] / [loadFailed]: edit mode reading the post (PHASE_015).
enum CreatePostStatus { loading, loadFailed, editing, posting, posted }

class CreatePostState extends Equatable {
  const CreatePostState({
    this.body = '',
    this.tag,
    this.customTag = '',
    this.photoPath,
    this.photoPreview,
    this.photoUrl,
    this.uploadingPhoto = false,
    this.isEdit = false,
    this.status = CreatePostStatus.editing,
    this.failure,
  });

  final String body;
  final PostTag? tag;

  /// The text typed for a `PostTag.custom` tag (kept while another tag is
  /// chosen, sent only with `PostTag.custom`).
  final String customTag;

  /// Uploaded `post-images` path of the attached photo (PHASE_010).
  final String? photoPath;

  /// The compressed photo, shown before posting.
  final Uint8List? photoPreview;

  /// Public URL of the post's saved photo, shown while editing until it is
  /// replaced or removed (PHASE_015).
  final String? photoUrl;

  /// A photo is being compressed and uploaded.
  final bool uploadingPhoto;

  /// Editing an existing post (Save) instead of a new one (Post).
  final bool isEdit;
  final CreatePostStatus status;
  final ValidationReason? failure;

  static const PostRules _rules = PostRules();

  bool get hasPhoto => photoPath != null;
  int get length => body.trim().length;

  /// No text and no photo yet (the post needs one of them).
  bool get isEmpty => body.trim().isEmpty && !hasPhoto;

  /// A custom tag is chosen and its text breaks the rules.
  bool get customTagInvalid =>
      tag == PostTag.custom && !_rules.isValidCustomTag(customTag);

  bool get canPost =>
      _rules.canPublish(
        body: body,
        tag: tag,
        hasPhoto: hasPhoto,
        customTag: customTag,
      ) &&
      status == CreatePostStatus.editing &&
      !uploadingPhoto;

  CreatePostState copyWith({
    String? body,
    PostTag? tag,
    String? customTag,
    String? Function()? photoPath,
    Uint8List? Function()? photoPreview,
    String? Function()? photoUrl,
    bool? uploadingPhoto,
    bool? isEdit,
    CreatePostStatus? status,
    ValidationReason? failure,
    bool clearFailure = false,
  }) {
    return CreatePostState(
      body: body ?? this.body,
      tag: tag ?? this.tag,
      customTag: customTag ?? this.customTag,
      photoPath: photoPath != null ? photoPath() : this.photoPath,
      photoPreview: photoPreview != null ? photoPreview() : this.photoPreview,
      photoUrl: photoUrl != null ? photoUrl() : this.photoUrl,
      uploadingPhoto: uploadingPhoto ?? this.uploadingPhoto,
      isEdit: isEdit ?? this.isEdit,
      status: status ?? this.status,
      failure: clearFailure ? null : failure ?? this.failure,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    body,
    tag,
    customTag,
    photoPath,
    photoPreview,
    photoUrl,
    uploadingPhoto,
    isEdit,
    status,
    failure,
  ];
}
