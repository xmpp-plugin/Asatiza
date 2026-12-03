import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/session/push_cubit.dart';
import 'core/session/session_cubit.dart';
import 'core/session/session_state.dart';
import 'core/theme/app_theme.dart';
import 'l10n/app_localizations.dart';

/// Root widget: light/dark theme from the design tokens (following the
/// phone setting), English localization and the session-aware router.
/// Expects [SessionCubit], [PushCubit] and the repositories above it (see
/// `main.dart`). Tells [PushCubit] who is signed in and which route is on
/// screen, and opens the route of a tapped notification.
class AsatizaApp extends StatefulWidget {
  const AsatizaApp({super.key});

  @override
  State<AsatizaApp> createState() => _AsatizaAppState();
}

class _AsatizaAppState extends State<AsatizaApp> {
  late final GoRouter _router = createAppRouter(context.read<SessionCubit>());

  @override
  void initState() {
    super.initState();
    _router.routerDelegate.addListener(_onRoute);
    _onSession(context.read<SessionCubit>().state);
  }

  @override
  void dispose() {
    _router.routerDelegate.removeListener(_onRoute);
    _router.dispose();
    super.dispose();
  }

  void _onRoute() {
    context.read<PushCubit>().locationChanged(
      _router.routerDelegate.currentConfiguration.uri.toString(),
    );
  }

  void _onSession(SessionState session) {
    final push = context.read<PushCubit>();
    final user = session.user;
    if (user == null) {
      if (push.userId != null) {
        push.signedOut();
      }
    } else {
      unawaited(push.signedIn(user.id));
    }
    _openPending();
  }

  /// Opens a tapped notification's route once the user is signed in (after
  /// the router has applied the sign-in).
  void _openPending() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      final push = context.read<PushCubit>();
      final route = push.state;
      if (route == null || !context.read<SessionCubit>().state.isSignedIn) {
        return;
      }
      push.opened();
      if (route == AppRoutes.alerts) {
        _router.go(route);
      } else {
        unawaited(_router.push<void>(route));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<SessionCubit, SessionState>(
          listener: (context, session) => _onSession(session),
        ),
        BlocListener<PushCubit, String?>(
          listener: (context, route) => _openPending(),
        ),
      ],
      child: _app(),
    );
  }

  Widget _app() {
    return MaterialApp.router(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: _router,
    );
  }
}
