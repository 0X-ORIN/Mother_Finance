import 'package:material_ui/material_ui.dart';

class AuthShell extends StatelessWidget {
	const AuthShell({
		super.key,
		required this.title,
		required this.subtitle,
		required this.children,
	});

	final String title;
	final String subtitle;
	final List<Widget> children;

	@override
	Widget build(BuildContext context) {
		final scheme = Theme.of(context).colorScheme;
		return Scaffold(
			body: Container(
				decoration: BoxDecoration(
					gradient: LinearGradient(
						begin: Alignment.topCenter,
						end: Alignment.bottomCenter,
						colors: [scheme.primaryContainer, scheme.surface],
					),
				),
				child: Center(
					child: SingleChildScrollView(
						padding: const EdgeInsets.all(24),
						child: ConstrainedBox(
							constraints: const BoxConstraints(maxWidth: 420),
							child: Card(
								child: Padding(
									padding: const EdgeInsets.all(32),
									child: Column(
										mainAxisSize: MainAxisSize.min,
										crossAxisAlignment: CrossAxisAlignment.stretch,
										children: [
											Icon(Icons.savings_outlined, size: 56, color: scheme.primary),
											const SizedBox(height: 8),
											Text(
												'Mother Finance',
												textAlign: TextAlign.center,
												style: Theme.of(context).textTheme.headlineSmall?.copyWith(
													fontWeight: FontWeight.w800,
												),
											),
											Text(
												'ØRIN System',
												textAlign: TextAlign.center,
												style: TextStyle(letterSpacing: 4, color: scheme.outline),
											),
											const SizedBox(height: 28),
											Text(
												title,
												style: Theme.of(context).textTheme.titleLarge?.copyWith(
													fontWeight: FontWeight.w700,
												),
											),
											const SizedBox(height: 4),
											Text(subtitle),
											const SizedBox(height: 20),
											...children,
										],
									),
								),
							),
						),
					),
				),
			),
		);
	}
}