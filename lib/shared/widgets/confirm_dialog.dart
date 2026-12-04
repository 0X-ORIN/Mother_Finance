import 'package:material_ui/material_ui.dart';

Future<bool> confirmDialog(
	BuildContext context, {
	required String title,
	required String message,
	String confirmLabel = 'Excluir',
}) async {
	final result = await showDialog<bool>(
		context: context,
		builder: (context) => AlertDialog(
			title: Text(title),
			content: Text(message),
			actions: [
				TextButton(
					onPressed: () => Navigator.pop(context, false),
					child: const Text('Voltar'),
				),
				FilledButton(
					onPressed: () => Navigator.pop(context, true),
					child: Text(confirmLabel),
				),
			],
		),
	);
	return result ?? false;
}