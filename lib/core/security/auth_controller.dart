import 'package:flutter/widgets.dart';

import 'auth_repository.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

enum AuthState { loading, needsSetup, locked, unlocked }

class AuthController extends ChangeNotifier {
	AuthController(this._repository);

	final AuthRepository _repository;

	AuthState state = AuthState.loading;
	String? userName;

	int _failedAttempts = 0;
	DateTime? _blockedUntil;

	Future<void> init() async {
		final user = await _repository.currentUser();
		userName = user?.name;
		state = user == null ? AuthState.needsSetup : AuthState.locked;
		notifyListeners();
	}

	Future<void> createProfile(String name, String password) async {
		await _repository.createUser(name, password);
		userName = name;
		state = AuthState.unlocked;
		notifyListeners();
	}

	Future<String?> unlock(String password) async {
		final now = DateTime.now();
		final blockedUntil = _blockedUntil;
		if (blockedUntil != null && now.isBefore(blockedUntil)) {
			final seconds = blockedUntil.difference(now).inSeconds + 1;
			return 'Muitas tentativas. Aguarde $seconds s.';
		}

		final ok = await _repository.verify(password);
		if (ok) {
			_failedAttempts = 0;
			_blockedUntil = null;
			state = AuthState.unlocked;
			notifyListeners();
			return null;
		}

		_failedAttempts++;
		if (_failedAttempts >= 5) {
			final wait = 30 * (_failedAttempts - 4);
			_blockedUntil = DateTime.now().add(Duration(seconds: wait));
			return 'Senha incorreta. Aguarde $wait s para tentar de novo.';
		}
		return 'Senha incorreta.';
	}

	void lock() {
		if (state != AuthState.unlocked) return;
		rootNavigatorKey.currentState?.popUntil((route) => route.isFirst);
		state = AuthState.locked;
		notifyListeners();
	}
}