import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../repositories/attachments_repository.dart';

class AttachmentsSection extends StatelessWidget {
	const AttachmentsSection({
		super.key,
		required this.repository,
		required this.transactionId,
		required this.pending,
		required this.onPendingChanged,
	});

	final AttachmentsRepository repository;
	final int? transactionId;
	final List<PlatformFile> pending;
	final VoidCallback onPendingChanged;

	Future<void> _pick() async {
		final files = await FilePicker.pickFiles(
			type: FileType.custom,
			allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
		);
		if (files.isEmpty) return;
		final id = transactionId;
		if (id != null) {
			for (final f in files) {
				final path = f.path;
				if (path != null) await repository.add(id, File(path), f.name);
			}
		} else {
			pending.addAll(files);
			onPendingChanged();
		}
	}

	Future<void> _open(Attachment a) async {
		final file = await repository.fileOf(a);
		if (await file.exists()) await OpenFilex.open(file.path);
	}

	Widget _leading(Attachment a) {
		if (a.fileType == 'pdf') return const Icon(Icons.picture_as_pdf_outlined, size: 32);
		if (a.fileType != 'image') return const Icon(Icons.insert_drive_file_outlined, size: 32);
		return FutureBuilder<File>(
			future: repository.fileOf(a),
			builder: (context, snapshot) {
				final file = snapshot.data;
				if (file == null) return const Icon(Icons.image_outlined, size: 32);
				return ClipRRect(
					borderRadius: BorderRadius.circular(8),
					child: Image.file(
						file,
						width: 40,
						height: 40,
						fit: BoxFit.cover,
						errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, size: 32),
					),
				);
			},
		);
	}

	@override
	Widget build(BuildContext context) {
		const hint = Padding(
			padding: EdgeInsets.only(bottom: 8),
			child: Text('Foto do boleto, comprovante ou PDF.'),
		);
		final id = transactionId;

		return Column(
			crossAxisAlignment: CrossAxisAlignment.start,
			children: [
				Row(
					children: [
						Text(
							'Anexos',
							style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
						),
						const Spacer(),
						TextButton.icon(
							onPressed: _pick,
							icon: const Icon(Icons.attach_file),
							label: const Text('Adicionar'),
						),
					],
				),
				if (id != null)
					StreamBuilder<List<Attachment>>(
						stream: repository.watchFor(id),
						builder: (context, snapshot) {
							final items = snapshot.data ?? <Attachment>[];
							if (items.isEmpty) return hint;
							return Column(
								children: [
									for (final a in items)
										ListTile(
											dense: true,
											contentPadding: EdgeInsets.zero,
											leading: _leading(a),
											title: Text(a.fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
											onTap: () => _open(a),
											trailing: IconButton(
												tooltip: 'Remover anexo',
												icon: const Icon(Icons.delete_outline),
												onPressed: () async {
													final ok = await confirmDialog(
														context,
														title: 'Remover anexo?',
														message: 'O arquivo "${a.fileName}" será apagado do app.',
														confirmLabel: 'Remover',
													);
													if (ok) await repository.remove(a);
												},
											),
										),
								],
							);
						},
					)
				else if (pending.isEmpty)
					hint
				else
					Column(
						children: [
							for (final f in pending)
								ListTile(
									dense: true,
									contentPadding: EdgeInsets.zero,
									leading: const Icon(Icons.attach_file),
									title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
									trailing: IconButton(
										tooltip: 'Tirar da lista',
										icon: const Icon(Icons.close),
										onPressed: () {
											pending.remove(f);
											onPendingChanged();
										},
									),
								),
						],
					),
			],
		);
	}
}