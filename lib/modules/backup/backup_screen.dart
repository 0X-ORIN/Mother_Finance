import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/backup/backup_service.dart';
import '../../shared/utilities/colors.dart';

class BackupScreen extends StatefulWidget {
	const BackupScreen({super.key, required this.service});

	final BackupService service;

	@override
	State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
	bool _busy = false;
	String? _error;
	BackupSummary? _done;
	String? _savedAs;
	RestoreResult? _restored;

	String _two(int n) => n.toString().padLeft(2, '0');

	String _stamp(DateTime d) =>
		'${d.year}-${_two(d.month)}-${_two(d.day)}_${_two(d.hour)}${_two(d.minute)}';

	String _dateTime(DateTime d) =>
		'${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

	String _size(int bytes) {
		if (bytes < 1024) return '$bytes B';
		if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
		return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
	}

	String _countsLine(Map<String, int> c) =>
		'${c['accounts'] ?? 0} contas · ${c['transactions'] ?? 0} lançamentos · '
		'${c['categories'] ?? 0} categorias · ${c['recurringRules'] ?? 0} contas fixas · '
		'${c['attachments'] ?? 0} anexos';

	Future<String?> _askPassword({
		required String title,
		required String message,
		required bool confirm,
	}) {
		final pass = TextEditingController();
		final again = TextEditingController();
		String? error;
		var obscure = true;

		return showDialog<String>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(title),
					content: SizedBox(
						width: 400,
						child: Column(
							mainAxisSize: MainAxisSize.min,
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Text(message),
								const SizedBox(height: 12),
								TextField(
									controller: pass,
									autofocus: true,
									obscureText: obscure,
									onSubmitted: confirm ? null : (_) => Navigator.pop(context, pass.text),
									decoration: InputDecoration(
										labelText: 'Senha do backup',
										suffixIcon: IconButton(
											icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
											onPressed: () => setState(() => obscure = !obscure),
										),
									),
								),
								if (confirm) ...[
									const SizedBox(height: 12),
									TextField(
										controller: again,
										obscureText: obscure,
										decoration: const InputDecoration(labelText: 'Confirmar senha do backup'),
									),
								],
								if (error != null)
									Padding(
										padding: const EdgeInsets.only(top: 12),
										child: Text(
											error!,
											style: TextStyle(color: Theme.of(context).colorScheme.error),
										),
									),
							],
						),
					),
					actions: [
						TextButton(
							onPressed: () => Navigator.pop(context),
							child: const Text('Cancelar'),
						),
						FilledButton(
							onPressed: () {
								if (confirm) {
									if (pass.text.length < 6) {
										setState(() => error = 'Use pelo menos 6 caracteres.');
										return;
									}
									if (pass.text != again.text) {
										setState(() => error = 'As senhas não são iguais.');
										return;
									}
								} else if (pass.text.isEmpty) {
									setState(() => error = 'Digite a senha.');
									return;
								}
								Navigator.pop(context, pass.text);
							},
							child: const Text('Continuar'),
						),
					],
				),
			),
		);
	}

	Future<void> _create() async {
		final password = await _askPassword(
			title: 'Senha do backup',
			message:
				'Essa senha protege o arquivo. Sem ela não dá para abrir o backup, e ela não pode ser recuperada.',
			confirm: true,
		);
		if (password == null || !mounted) return;

		setState(() {
			_busy = true;
			_error = null;
			_done = null;
			_savedAs = null;
			_restored = null;
		});

		try {
			final result = await widget.service.createBackup(password);
			final saved = await FilePicker.saveFile(
				dialogTitle: 'Salvar backup',
				fileName: 'MotherFinance_${_stamp(DateTime.now())}.mfbak',
				bytes: result.bytes,
				mimeType: 'application/octet-stream',
			);
			if (!mounted) return;
			setState(() {
				_busy = false;
				if (saved == null) {
					_error = 'Nenhum arquivo foi salvo (você cancelou a escolha do local).';
				} else {
					_done = result.summary;
					_savedAs = saved.toString();
				}
			});
		} catch (e) {
			if (!mounted) return;
			setState(() {
				_busy = false;
				_error = 'Não foi possível criar o backup: $e';
			});
		}
	}

	Future<void> _restore() async {
		final picked = await FilePicker.pickFile(
			type: FileType.custom,
			allowedExtensions: ['mfbak'],
		);
		if (picked == null || !mounted) return;
		final path = picked.path;
		if (path == null) {
			setState(() => _error = 'Não foi possível ler o arquivo escolhido.');
			return;
		}

		final password = await _askPassword(
			title: 'Senha do backup',
			message: 'Digite a senha que você usou ao criar este backup.',
			confirm: false,
		);
		if (password == null || !mounted) return;

		setState(() {
			_busy = true;
			_error = null;
			_done = null;
			_savedAs = null;
			_restored = null;
		});

		try {
			final bytes = await File(path).readAsBytes();
			final contents = await widget.service.readBackup(bytes, password);
			final current = await widget.service.currentCounts();
			if (!mounted) return;
			setState(() => _busy = false);

			final go = await _confirmRestore(contents, current);
			if (go != true || !mounted) return;

			setState(() => _busy = true);
			final result = await widget.service.restore(contents, password);
			if (!mounted) return;
			setState(() {
				_busy = false;
				_restored = result;
			});
		} catch (e) {
			if (!mounted) return;
			setState(() {
				_busy = false;
				_error = '$e';
			});
		}
	}

	Future<bool?> _confirmRestore(BackupContents contents, Map<String, int> current) {
		final manifest = contents.manifest;
		final created = DateTime.tryParse('${manifest['createdAt']}')?.toLocal();
		final counts = (manifest['counts'] as Map).map(
			(k, v) => MapEntry(k as String, (v as num).toInt()),
		);
		final missing = (manifest['missingAttachments'] as List?) ?? [];
		final hasCurrent = current.values.any((v) => v > 0);

		return showDialog<bool>(
			context: context,
			builder: (context) => AlertDialog(
				title: const Text('Restaurar este backup?'),
				content: SizedBox(
					width: 460,
					child: Column(
						mainAxisSize: MainAxisSize.min,
						crossAxisAlignment: CrossAxisAlignment.start,
						children: [
							Text(
								'Backup de ${created == null ? '?' : _dateTime(created)} (app ${manifest['appVersion']})',
								style: const TextStyle(fontWeight: FontWeight.w700),
							),
							const SizedBox(height: 8),
							Text('No backup: ${_countsLine(counts)}'),
							const SizedBox(height: 4),
							Text('Agora no app: ${_countsLine(current)}'),
							if (missing.isNotEmpty) ...[
								const SizedBox(height: 8),
								Text(
									'${missing.length} anexo(s) já estavam ausentes quando o backup foi feito e não poderão ser restaurados.',
									style: const TextStyle(color: expenseColor),
								),
							],
							const SizedBox(height: 16),
							Text(
								hasCurrent
									? 'Os dados atuais serão SUBSTITUÍDOS pelos do backup. Antes disso, o app guarda uma cópia de segurança automática dos dados de hoje.'
									: 'O app está vazio, então nada será perdido.',
							),
						],
					),
				),
				actions: [
					TextButton(
						onPressed: () => Navigator.pop(context, false),
						child: const Text('Voltar'),
					),
					FilledButton(
						onPressed: () => Navigator.pop(context, true),
						child: const Text('Restaurar'),
					),
				],
			),
		);
	}

	Widget _infoCard({
		required IconData icon,
		required String title,
		required String text,
		required Widget button,
	}) {
		return Card(
			child: Padding(
				padding: const EdgeInsets.all(20),
				child: Column(
					crossAxisAlignment: CrossAxisAlignment.start,
					children: [
						Row(
							children: [
								Icon(icon, color: Theme.of(context).colorScheme.primary),
								const SizedBox(width: 12),
								Text(
									title,
									style: Theme.of(context).textTheme.titleMedium?.copyWith(
										fontWeight: FontWeight.w700,
									),
								),
							],
						),
						const SizedBox(height: 12),
						Text(text),
						const SizedBox(height: 20),
						button,
					],
				),
			),
		);
	}

	@override
	Widget build(BuildContext context) {
		final done = _done;
		final restored = _restored;
		final spinner = const SizedBox(
			height: 18,
			width: 18,
			child: CircularProgressIndicator(strokeWidth: 2),
		);

		return Scaffold(
			appBar: AppBar(title: const Text('Backup')),
			body: Center(
				child: ConstrainedBox(
					constraints: const BoxConstraints(maxWidth: 640),
					child: ListView(
						padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
						children: [
							_infoCard(
								icon: Icons.shield_outlined,
								title: 'Criar backup',
								text:
									'Cria um único arquivo (.mfbak) com todas as contas, lançamentos, categorias e anexos, protegido por uma senha que você escolhe. Guarde uma cópia fora do computador, como em um pendrive. O backup não inclui a senha de entrada do app.',
								button: FilledButton.icon(
									onPressed: _busy ? null : _create,
									icon: _busy ? spinner : const Icon(Icons.backup_outlined),
									label: Text(_busy ? 'Trabalhando...' : 'Criar backup'),
								),
							),
							_infoCard(
								icon: Icons.settings_backup_restore,
								title: 'Restaurar backup',
								text:
									'Escolha um arquivo .mfbak e digite a senha dele. O app confere o arquivo e mostra o que vai ser restaurado antes de mudar qualquer coisa. Funciona também em uma instalação nova.',
								button: OutlinedButton.icon(
									onPressed: _busy ? null : _restore,
									icon: const Icon(Icons.folder_open_outlined),
									label: const Text('Escolher arquivo .mfbak'),
								),
							),
							if (_error != null)
								Card(
									color: expenseColor.withValues(alpha: 0.10),
									child: Padding(
										padding: const EdgeInsets.all(16),
										child: Text(_error!),
									),
								),
							if (done != null)
								Card(
									color: incomeColor.withValues(alpha: 0.10),
									child: Padding(
										padding: const EdgeInsets.all(20),
										child: Column(
											crossAxisAlignment: CrossAxisAlignment.start,
											children: [
												const Row(
													children: [
														Icon(Icons.check_circle, color: incomeColor),
														SizedBox(width: 8),
														Text(
															'Backup criado e conferido',
															style: TextStyle(fontWeight: FontWeight.w700),
														),
													],
												),
												const SizedBox(height: 12),
												Text('Arquivo: $_savedAs'),
												Text('Tamanho: ${_size(done.sizeBytes)}'),
												const SizedBox(height: 8),
												Text(_countsLine(done.counts)),
												if (done.missingAttachments.isNotEmpty) ...[
													const SizedBox(height: 12),
													Text(
														'Atenção: ${done.missingAttachments.length} anexo(s) não foram encontrados no disco e ficaram de fora: '
														'${done.missingAttachments.join(', ')}.',
														style: const TextStyle(color: expenseColor),
													),
												],
											],
										),
									),
								),
							if (restored != null)
								Card(
									color: incomeColor.withValues(alpha: 0.10),
									child: Padding(
										padding: const EdgeInsets.all(20),
										child: Column(
											crossAxisAlignment: CrossAxisAlignment.start,
											children: [
												const Row(
													children: [
														Icon(Icons.check_circle, color: incomeColor),
														SizedBox(width: 8),
														Text(
															'Backup restaurado',
															style: TextStyle(fontWeight: FontWeight.w700),
														),
													],
												),
												const SizedBox(height: 12),
												Text('Agora no app: ${_countsLine(restored.counts)}'),
												const SizedBox(height: 8),
												const Text('Os dados já aparecem no Painel, nas Contas e nos Lançamentos.'),
												if (restored.safetyBackupPath != null) ...[
													const SizedBox(height: 8),
													Text(
														'Cópia de segurança dos dados anteriores: ${restored.safetyBackupPath}',
													),
												],
												if (restored.skippedAttachments > 0) ...[
													const SizedBox(height: 8),
													Text(
														'${restored.skippedAttachments} anexo(s) não puderam ser restaurados porque o arquivo não estava no backup.',
														style: const TextStyle(color: expenseColor),
													),
												],
											],
										),
									),
								),
						],
					),
				),
			),
		);
	}
}