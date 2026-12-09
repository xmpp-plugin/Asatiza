import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';

import '../../../data/models/conversation.dart';
import '../../../data/models/message.dart';
import '../../../data/models/profile.dart';

enum ChatStatus { loading, ready, unavailable }

/// 18 Chat conversation.
class ChatState extends Equatable {
  const ChatState({
    this.status = ChatStatus.loading,
    this.other,
    this.conversation,
    this.messages = const <Message>[],
    this.sending = false,
    this.uploadingPhoto = false,
    this.error,
    this.hidden = false,
  });

  final ChatStatus status;

  /// The person you are chatting with.
  final Profile? other;
  final Conversation? conversation;

  /// Oldest first.
  final List<Message> messages;
  final bool sending;

  /// A photo is being compressed and uploaded.
  final bool uploadingPhoto;

  /// Why the last send failed (shown once as a snackbar); null otherwise.
  final ValidationReason? error;

  /// The chat is not available because of a block by the other person (or
  /// it no longer exists): a neutral "You can't reply" (never "blocked").
  final bool hidden;

  /// The viewer blocked the other person: read-only history + Unblock bar.
  bool get blockedByMe => conversation?.blockedByMe ?? false;

  /// False after the connection was removed: history only (PHASE_009).
  bool get canSend => conversation?.canSend ?? false;

  ChatState copyWith({
    ChatStatus? status,
    Profile? other,
    Conversation? conversation,
    List<Message>? messages,
    bool? sending,
    bool? uploadingPhoto,
    ValidationReason? Function()? error,
    bool? hidden,
  }) {
    return ChatState(
      status: status ?? this.status,
      other: other ?? this.other,
      conversation: conversation ?? this.conversation,
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      uploadingPhoto: uploadingPhoto ?? this.uploadingPhoto,
      error: error != null ? error() : this.error,
      hidden: hidden ?? this.hidden,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    status,
    other,
    conversation,
    messages,
    sending,
    uploadingPhoto,
    error,
    hidden,
  ];
}
