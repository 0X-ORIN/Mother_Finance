import 'package:material_ui/material_ui.dart';

import '../../core/security/auth_controller.dart';
import 'auth_shell.dart';

class LockScreen extends StatefulWidget {
	const LockScreen({super.key, required this.controller});

	final AuthController controller;

	@override
	State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
	final _pass = TextEditingController();
	bool _obscure = true;
	bool _busy = false;
	String? _error;

	@override
	void dispose() {
		_pass.dispose();
		super.dispose();
	}

	Future<void> _submit() async {
		if (_pass.text.isEmpty || _busy) return;
		setState(() {
			_busy = true;
			_error = null;
		});
		final error = await widget.controller.unlock(_pass.text);
		if (!mounted) return;
		setState(() {
			_busy = false;
			_error = error;
			if (error != null) _pass.clear();
		});
	}

	@override
	Widget build(BuildContext context) {
		final name = widget.controller.userName;
		return AuthShell(
			title: name == null ? 'Bem-vinda de volta!' : 'Olá, $name!',
			subtitle: 'Digite a sua senha ou PIN para entrar.',
			children: [
				TextField(
					controller: _pass,
					autofocus: true,
					enabled: !_busy,
					obscureText: _obscure,
					onSubmitted: (_) => _submit(),
					decoration: InputDecoration(
						labelText: 'Senha ou PIN',
						suffixIcon: IconButton(
							icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
							onPressed: () => setState(() => _obscure = !_obscure),
						),
					),
				),
				if (_error != null) ...[
					const SizedBox(height: 12),
					Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
				],
				const SizedBox(height: 20),
				FilledButton(
					onPressed: _busy ? null : _submit,
					child: _busy
						? const SizedBox(
								height: 20,
								width: 20,
								child: CircularProgressIndicator(strokeWidth: 2),
							)
						: const Text('Entrar'),
				),
			],
		);
	}
}