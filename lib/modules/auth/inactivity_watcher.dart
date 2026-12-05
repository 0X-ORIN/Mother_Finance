import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class InactivityWatcher extends StatefulWidget {
	const InactivityWatcher({
		super.key,
		required this.timeout,
		required this.onTimeout,
		required this.child,
		this.awayLimit = const Duration(minutes: 1),
	});

	final Duration timeout;
	final Duration awayLimit;
	final VoidCallback onTimeout;
	final Widget child;

	@override
	State<InactivityWatcher> createState() => _InactivityWatcherState();
}

class _InactivityWatcherState extends State<InactivityWatcher> with WidgetsBindingObserver {
	Timer? _timer;
	DateTime? _leftAt;

	@override
	void initState() {
		super.initState();
		WidgetsBinding.instance.addObserver(this);
		HardwareKeyboard.instance.addHandler(_onKey);
		_reset();
	}

	@override
	void dispose() {
		_timer?.cancel();
		HardwareKeyboard.instance.removeHandler(_onKey);
		WidgetsBinding.instance.removeObserver(this);
		super.dispose();
	}

	bool _onKey(KeyEvent event) {
		_reset();
		return false;
	}

	void _reset() {
		_timer?.cancel();
		_timer = Timer(widget.timeout, widget.onTimeout);
	}

	@override
	void didChangeAppLifecycleState(AppLifecycleState state) {
		if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
			_leftAt ??= DateTime.now();
		} else if (state == AppLifecycleState.resumed) {
			final left = _leftAt;
			_leftAt = null;
			if (left != null && DateTime.now().difference(left) > widget.awayLimit) {
				widget.onTimeout();
			}
		}
	}

	@override
	Widget build(BuildContext context) {
		return Listener(
			behavior: HitTestBehavior.translucent,
			onPointerDown: (_) => _reset(),
			onPointerMove: (_) => _reset(),
			onPointerHover: (_) => _reset(),
			onPointerSignal: (_) => _reset(),
			child: widget.child,
		);
	}
}