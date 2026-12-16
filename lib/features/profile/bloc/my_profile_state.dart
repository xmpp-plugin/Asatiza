import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';

import '../../../data/models/profile.dart';

/// 20a / 20c My profile.
class MyProfileState extends Equatable {
  const MyProfileState({
    this.profile,
    this.connectionCount = 0,
    this.loadError,
  });

  final Profile? profile;

  final int connectionCount;

  /// Set when the profile could not be loaded (`network` / `unexpected`).
  final ValidationReason? loadError;

  MyProfileState copyWith({
    Profile? profile,
    int? connectionCount,
    ValidationReason? loadError,
  }) {
    return MyProfileState(
      profile: profile ?? this.profile,
      connectionCount: connectionCount ?? this.connectionCount,
      loadError: loadError ?? this.loadError,
    );
  }

  @override
  List<Object?> get props => <Object?>[profile, connectionCount, loadError];
}
