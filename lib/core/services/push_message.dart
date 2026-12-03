import 'package:equatable/equatable.dart';

/// One push as the app sees it: the text shown and the data that says where
/// it leads (`type`, `actor_id`, `post_id`, `sender_id`; see `PushTarget`).
class PushMessage extends Equatable {
  const PushMessage({
    this.title,
    this.body,
    this.data = const <String, String>{},
  });

  final String? title;
  final String? body;
  final Map<String, String> data;

  @override
  List<Object?> get props => <Object?>[title, body, data];
}
