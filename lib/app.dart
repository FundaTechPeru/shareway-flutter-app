import 'package:flutter/material.dart';

import 'app_routes.dart';
import 'auth/application/session_controller.dart';
import 'auth/presentation/session_gate.dart';
import 'driver/data/demo_driver_repository.dart';
import 'driver/data/driver_api_repository.dart';
import 'driver/presentation/driver_controller.dart';
import 'driver/presentation/driver_shell.dart';
import 'shared/data/shareway_api_client.dart';
import 'shared/theme/app_theme.dart';

class ShareWayApp extends StatefulWidget {
  const ShareWayApp({super.key, this.session, this.driverController});

  /// Injected in tests; by default the app talks to the configured gateway.
  final SessionController? session;
  final DriverController? driverController;

  @override
  State<ShareWayApp> createState() => _ShareWayAppState();
}

class _ShareWayAppState extends State<ShareWayApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final SessionController _session =
      widget.session ??
      SessionController(
        repository: DriverApiRepository(client: ShareWayApiClient()),
      );
  late final DriverController _driverController =
      widget.driverController ?? DriverController(DemoDriverRepository());
  String? _lastRole;

  /// `--dart-define=SHAREWAY_API_BASE_URL=` (empty) opens the offline driver
  /// demo without a session.
  late final bool _demoMode =
      widget.session == null && ShareWayApiClient.defaultBaseUrl.trim().isEmpty;

  @override
  void initState() {
    super.initState();
    if (_demoMode) return;
    _session.addListener(_onSessionChanged);
    if (_session.status == SessionStatus.restoring) _session.restore();
  }

  @override
  void dispose() {
    if (!_demoMode) {
      _session.removeListener(_onSessionChanged);
      if (widget.session == null) _session.dispose();
    }
    super.dispose();
  }

  /// When the user signs out (or the session expires) or their role changes,
  /// drop every pushed route so the [SessionGate] shows the right screen.
  void _onSessionChanged() {
    final role = _session.account?.role;
    final previous = _lastRole;
    _lastRole = role;
    if (previous != null && previous != role) {
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_demoMode) {
      return MaterialApp(
        title: 'ShareWay',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: DriverShell(controller: _driverController),
      );
    }
    return SessionScope(
      controller: _session,
      child: MaterialApp(
        title: 'ShareWay',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        navigatorKey: _navigatorKey,
        home: SessionGate(driverController: _driverController),
        routes: buildAppRoutes(driverController: _driverController),
      ),
    );
  }
}
