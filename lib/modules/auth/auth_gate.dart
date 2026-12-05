import 'package:material_ui/material_ui.dart';

import '../../core/security/auth_controller.dart';
import 'inactivity_watcher.dart';
import 'lock_screen.dart';
import 'setup_screen.dart';

const lockTimeout = Duration(minutes: 5);

class AuthGate extends StatelessWidget {
	const AuthGate({super.key, required this.controller, required this.child});

	final AuthController controller;
	final Widget child;

	@override
	Widget build(BuildContext context) {
		return ListenableBuilder(
			listenable: controller,
			builder: (context, _) => switch (controller.state) {
				AuthState.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
				AuthState.needsSetup => SetupScreen(controller: controller),
				AuthState.locked => LockScreen(controller: controller),
				AuthState.unlocked => InactivityWatcher(
					timeout: lockTimeout,
					onTimeout: controller.lock,
					child: child,
				),
			},
		);
	}
}