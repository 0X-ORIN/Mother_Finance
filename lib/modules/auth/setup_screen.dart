import 'package:material_ui/material_ui.dart';

import '../../core/security/auth_controller.dart';
import 'auth_shell.dart';

class SetupScreen extends StatefulWidget {
	const SetupScreen({super.key, required this.controller});

	final AuthController controller;

	@override
	State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
	final _name = TextEditingController();
	final _pass = TextEditingController();
	final _confirm = TextEditingController();
	bool _obscure = true;
	bool _busy = false;
	String? _error;

	@override
	void dispose() {
		_name.dispose();
		_pass.dispose();
		_confirm.dispose();
		super.dispose();
	}

	Future<void> _submit() async {
		final name = _name.text.trim();
		final pass = _pass.text;
		if (name.isEmpty) {
			setState(() => _error = 'Informe o seu nome.');
			return;
		}
		if (pass.length < 4) {
			setState(() => _error = 'Use pelo menos 4 caracteres.');
			return;
		}
		if (pass != _confirm.text) {
			setState(() => _error = 'As senhas não são iguais.');
			return;
		}
		setState(() {
			_busy = true;
			_error = null;
		});
		await widget.controller.createProfile(name, pass);
	}

	@override
	Widget build(BuildContext context) {
		return AuthShell(
			title: 'Bem-vinda!',
			subtitle: 'Crie o seu perfil e uma senha ou PIN para proteger o app.',
			children: [
				TextField(
					controller: _name,
					enabled: !_busy,
					decoration: const InputDecoration(labelText: 'Seu nome'),
				),
				const SizedBox(height: 12),
				TextField(
					controller: _pass,
					enabled: !_busy,
					obscureText: _obscure,
					decoration: InputDecoration(
						labelText: 'Senha ou PIN',
						suffixIcon: IconButton(
							icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
							onPressed: () => setState(() => _obscure = !_obscure),
						),
					),
				),
				const SizedBox(height: 12),
				TextField(
					controller: _confirm,
					enabled: !_busy,
					obscureText: _obscure,
					onSubmitted: (_) => _submit(),
					decoration: const InputDecoration(labelText: 'Confirmar senha ou PIN'),
				),
				const SizedBox(height: 12),
				Text(
					'Anote em um lugar seguro: o app funciona sem internet, então não existe "esqueci a senha".',
					style: Theme.of(context).textTheme.bodySmall,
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
						: const Text('Criar perfil e entrar'),
				),
			],
		);
	}
}