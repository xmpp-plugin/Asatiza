import 'package:asatiza/core/router/app_routes.dart';
import 'package:asatiza/core/services/push_message.dart';
import 'package:asatiza/core/session/push_cubit.dart';
import 'package:asatiza/core/session/push_target.dart';
import 'package:asatiza/core/session/session_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_local_notification_service.dart';
import '../../fakes/data/mock_profiles.dart';
import '../../fakes/fake_push_messaging_service.dart';
import '../../fakes/mock_auth_repository.dart';
import '../../fakes/mock_notification_repository.dart';
import '../../fakes/mock_profile_repository.dart';

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('PushTarget', () {
    test('every push type leads to its screen', () {
      expect(
        PushTarget.route(<String, String>{'type': 'message', 'sender_id': 'u'}),
        AppRoutes.chat('u'),
      );
      expect(
        PushTarget.route(<String, String>{
          'type': 'request_accepted',
          'actor_id': 'a',
        }),
        AppRoutes.chat('a'),
      );
      expect(
        PushTarget.route(<String, String>{
          'type': 'connection_request',
          'actor_id': 'a',
        }),
        AppRoutes.profile('a'),
      );
      for (final type in <String>['comment', 'reply', 'likes', 'new_post']) {
        expect(
          PushTarget.route(<String, String>{'type': type, 'post_id': 'p'}),
          AppRoutes.post('p'),
        );
      }
      expect(
        PushTarget.route(<String, String>{'type': 'teacher_approved'}),
        AppRoutes.alerts,
      );
      expect(
        PushTarget.route(<String, String>{'type': 'teacher_needs_changes'}),
        AppRoutes.alerts,
      );
      expect(PushTarget.route(<String, String>{'type': 'comment'}), isNull);
      expect(PushTarget.route(<String, String>{'type': 'unknown'}), isNull);
    });

    test('a message is suppressed only while its chat is open', () {
      final data = <String, String>{'type': 'message', 'sender_id': 'u'};
      expect(PushTarget.suppressed(data, AppRoutes.chat('u')), isTrue);
      expect(PushTarget.suppressed(data, AppRoutes.chat('x')), isFalse);
      expect(PushTarget.suppressed(data, AppRoutes.home), isFalse);
      expect(
        PushTarget.suppressed(<String, String>{
          'type': 'comment',
          'post_id': 'p',
        }, AppRoutes.chat('u')),
        isFalse,
      );
    });
  });

  group('PushCubit', () {
    late MockNotificationRepository notifications;
    late FakePushMessagingService push;
    late FakeLocalNotificationService local;
    late PushCubit cubit;

    setUp(() {
      notifications = MockNotificationRepository();
      push = FakePushMessagingService();
      local = FakeLocalNotificationService();
      cubit = PushCubit(notifications, push, local);
    });

    tearDown(() => cubit.close());

    test('sign-in asks permission and registers the phone; refresh '
        're-registers', () async {
      await cubit.signedIn('u1');
      expect(push.permissionRequests, 1);
      expect(notifications.devices, <String, String>{'token-1': 'u1'});
      await cubit.signedIn('u1');
      expect(push.permissionRequests, 1);
      push.refresh.add('token-2');
      await settle();
      expect(notifications.devices['token-2'], 'u1');
    });

    test(
      'a foreground push shows a banner, except for the open chat',
      () async {
        await cubit.signedIn('u1');
        const message = PushMessage(
          title: 'Ahmed',
          body: 'Assalamu alaikum',
          data: <String, String>{'type': 'message', 'sender_id': 'a'},
        );
        push.foreground.add(message);
        await settle();
        expect(local.shown, hasLength(1));
        expect(local.shown.single.payload, AppRoutes.chat('a'));

        cubit.locationChanged(AppRoutes.chat('a'));
        push.foreground.add(message);
        await settle();
        expect(local.shown, hasLength(1));

        cubit.locationChanged(AppRoutes.home);
        push.foreground.add(
          const PushMessage(
            title: 'Ahmed',
            body: 'liked your post',
            data: <String, String>{'type': 'likes', 'post_id': 'p'},
          ),
        );
        await settle();
        expect(local.shown.last.payload, AppRoutes.post('p'));
      },
    );

    test('nothing is shown or opened while signed out', () async {
      push.foreground.add(
        const PushMessage(title: 'x', body: 'y', data: <String, String>{}),
      );
      local.taps.add(AppRoutes.post('p'));
      await settle();
      expect(local.shown, isEmpty);
      expect(cubit.state, isNull);
    });

    test('taps on a push or a banner request their route', () async {
      await cubit.signedIn('u1');
      push.opened.add(
        const PushMessage(
          data: <String, String>{'type': 'connection_request', 'actor_id': 'a'},
        ),
      );
      await settle();
      expect(cubit.state, AppRoutes.profile('a'));
      cubit.opened();
      expect(cubit.state, isNull);
      local.taps.add(AppRoutes.post('p'));
      await settle();
      expect(cubit.state, AppRoutes.post('p'));
    });

    test('the push that started the app is opened after sign-in', () async {
      await cubit.close();
      push = FakePushMessagingService(
        initial: const PushMessage(
          data: <String, String>{'type': 'message', 'sender_id': 's'},
        ),
      );
      cubit = PushCubit(notifications, push, local);
      await cubit.signedIn('u1');
      expect(cubit.state, AppRoutes.chat('s'));
    });

    test('log-out removes the phone and deletes the token', () async {
      await cubit.signedIn('u1');
      await cubit.beforeLogOut();
      expect(notifications.devices, isEmpty);
      expect(push.deletedTokens, 1);
      expect(cubit.userId, isNull);
    });
  });

  test('SessionCubit runs beforeLogOut before signing out', () async {
    final profiles = MockProfileRepository();
    final auth = MockAuthRepository(profiles);
    var calls = 0;
    var signedInDuringHook = false;
    late final SessionCubit session;
    session = SessionCubit(
      auth,
      profiles,
      beforeLogOut: () async {
        calls++;
        signedInDuringHook = session.state.isSignedIn;
      },
    );
    final user = await profiles.watchProfile(MockIds.ahmed).first;
    session.signedIn(user);
    await session.logOut();
    expect(calls, 1);
    expect(signedInDuringHook, isTrue);
    expect(session.state.isSignedIn, isFalse);
    await session.close();
  });
}
