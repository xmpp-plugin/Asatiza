import 'package:asatiza/core/session/session_cubit.dart';
import 'package:asatiza/core/theme/app_theme.dart';
import 'package:asatiza/core/widgets/app_icon.dart';
import 'package:asatiza/core/widgets/main_tab_bar.dart';
import 'package:asatiza/data/models/app_notification.dart';
import 'package:asatiza/data/models/enums/notification_type.dart';
import 'package:asatiza/data/models/enums/user_role.dart';
import 'package:asatiza/data/models/profile.dart';
import 'package:asatiza/features/connections/presentation/connections_screen.dart';
import 'package:asatiza/features/discover/presentation/search_results_screen.dart';
import 'package:asatiza/features/notifications/bloc/notifications_state.dart';
import 'package:asatiza/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  group('MainTabBar', () {
    Future<void> pump(WidgetTester tester, MainTabBar bar) {
      final app = TestApp();
      return tester.pumpWidget(
        BlocProvider<SessionCubit>.value(
          value: app.session,
          child: MaterialApp(
            theme: AppTheme.light(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(body: bar),
          ),
        ),
      );
    }

    testWidgets('placeholder, typing and action', (tester) async {
      final typed = <String>[];
      var taps = 0;
      await pump(
        tester,
        MainTabBar(
          placeholder: 'Search chats',
          onSearchChanged: typed.add,
          actionIcon: AppIcon.people,
          actionLabel: 'My connections',
          onAction: () => taps++,
        ),
      );
      expect(find.text('Search chats'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'omar');
      expect(typed, <String>['omar']);
      await tester.tap(find.byTooltip('My connections'));
      expect(taps, 1);
      expect(tester.getSize(find.byType(MainTabBar)).height, 56);
    });

    testWidgets('disabled action ignores taps; badge shows the count', (
      tester,
    ) async {
      await pump(
        tester,
        MainTabBar(
          placeholder: 'Search teachers',
          onSearchChanged: (_) {},
          actionIcon: AppIcon.sliders,
          actionLabel: 'Filters, 2 active',
          actionBadge: 2,
          onAction: null,
        ),
      );
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.byTooltip('Filters, 2 active'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('main tabs', () {
    testWidgets('Notifications: no bar action; Mark all read by New', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await tester.tap(find.bySemanticsLabel('Alerts'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Mark all read'), findsNothing);
      expect(find.text('New'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(find.text('New'), findsNothing);
      expect(find.text('Mark all read'), findsNothing);
      await app.stop(tester);
    });

    testWidgets('all 4 tabs show the bar', (tester) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      expect(find.byType(MainTabBar), findsOneWidget);
      for (final tab in <String>['Teachers', 'Chats', 'Alerts']) {
        await tester.tap(find.bySemanticsLabel(tab));
        await tester.pumpAndSettle();
        expect(find.byType(MainTabBar), findsOneWidget, reason: tab);
      }
      await app.stop(tester);
    });

    testWidgets('Home: pill opens search, action opens My connections', (
      tester,
    ) async {
      final app = TestApp();
      await app.startSignedIn(tester);
      await tester.tap(
        find.bySemanticsLabel('Search teachers, posts, subjects'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SearchResultsScreen), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('My connections'));
      await tester.pumpAndSettle();
      expect(find.byType(ConnectionsScreen), findsOneWidget);
      await app.stop(tester);
    });
  });

  group('NotificationsState search', () {
    final omar = Profile(
      id: 'omar',
      role: UserRole.student,
      fullName: 'Omar Farooq',
      createdAt: DateTime(2026),
    );
    final zainab = Profile(
      id: 'zainab',
      role: UserRole.student,
      fullName: 'Zainab Ali',
      createdAt: DateTime(2026),
    );
    AppNotification n(
      String id,
      String actor, {
      String? text,
      bool read = false,
    }) => AppNotification(
      id: id,
      userId: 'me',
      type: NotificationType.comment,
      createdAt: DateTime(2026),
      actorId: actor,
      text: text,
      read: read,
    );
    final state = NotificationsState(
      loading: false,
      items: <AppNotification>[
        n('1', 'omar', text: 'MashaAllah, beautiful recitation'),
        n('2', 'zainab', text: 'JazakAllah', read: true),
      ],
      people: <String, Profile>{'omar': omar, 'zainab': zainab},
    );

    test('empty query shows all', () {
      expect(state.unread.length + state.earlier.length, 2);
      expect(state.searching, isFalse);
    });

    test('filters by person name, case-insensitive', () {
      final s = state.copyWith(query: 'ZAINAB');
      expect(s.unread, isEmpty);
      expect(s.earlier.single.id, '2');
    });

    test('filters by text', () {
      final s = state.copyWith(query: 'recitation');
      expect(s.unread.single.id, '1');
      expect(s.earlier, isEmpty);
    });
  });
}
