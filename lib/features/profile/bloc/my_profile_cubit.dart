import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/connection.dart';
import '../../../data/models/enums/connection_status.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/connection_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import 'my_profile_state.dart';

/// The signed-in user's own profile and connection count (My profile and
/// the menu drawer); the "Looking for a teacher" switch saves straight away.
/// Own posts live in `MyPostsCubit` (PHASE_014).
class MyProfileCubit extends Cubit<MyProfileState> {
  MyProfileCubit(
    this._profiles,
    ConnectionRepository connections, {
    required this.viewerId,
  }) : super(const MyProfileState()) {
    _profileSub = _profiles
        .watchProfile(viewerId)
        .listen(
          (p) => _emit(state.copyWith(profile: p)),
          onError: (Object e) => _emit(
            state.copyWith(
              loadError: e is Failure
                  ? e.displayReason
                  : ValidationReason.unexpected,
            ),
          ),
        );
    _connectionsSub = connections
        .watchConnections(viewerId)
        .listen(
          (list) => _emit(
            state.copyWith(
              connectionCount: list
                  .where((c) => c.status == ConnectionStatus.accepted)
                  .length,
            ),
          ),
          onError: (Object _) {},
        );
  }

  final ProfileRepository _profiles;
  final String viewerId;
  StreamSubscription<Profile>? _profileSub;
  StreamSubscription<List<Connection>>? _connectionsSub;

  void _emit(MyProfileState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  Future<void> lookingChanged(bool looking) async {
    final p = state.profile;
    final s = p?.studentDetails;
    if (p == null || s == null) {
      return;
    }
    await _profiles.updateProfile(
      p.copyWith(studentDetails: s.copyWith(lookingForTeacher: looking)),
    );
  }

  @override
  Future<void> close() async {
    await _profileSub?.cancel();
    await _connectionsSub?.cancel();
    return super.close();
  }
}
