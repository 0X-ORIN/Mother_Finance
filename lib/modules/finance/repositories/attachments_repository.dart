import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/storage/attachment_storage.dart';

class AttachmentsRepository {
	AttachmentsRepository(this._db, this._storage);

	final AppDatabase _db;
	final AttachmentStorage _storage;

	Stream<List<Attachment>> watchFor(int transactionId) {
		return (_db.select(_db.attachments)
					..where((t) => t.transactionId.equals(transactionId))
					..orderBy([(t) => OrderingTerm(expression: t.createdAt)]))
				.watch();
	}

	Future<void> add(int transactionId, File source, String originalName) async {
		final ext = p.extension(originalName).toLowerCase();
		final storedName = '${const Uuid().v4()}$ext';
		final relative = await _storage.save(source, storedName);
		await _db.into(_db.attachments).insert(
					AttachmentsCompanion.insert(
						transactionId: transactionId,
						fileName: originalName,
						filePath: relative,
						fileType: _typeOf(ext),
					),
				);
	}

	Future<void> remove(Attachment attachment) async {
		await (_db.delete(_db.attachments)..where((t) => t.id.equals(attachment.id))).go();
		await _storage.deleteFile(attachment.filePath);
	}

	Future<File> fileOf(Attachment attachment) => _storage.resolve(attachment.filePath);

	/// Apaga do disco os arquivos que não têm mais registro no banco
	/// (por exemplo, depois de excluir um lançamento com anexos).
	Future<void> cleanupOrphans() async {
		final known = (await _db.select(_db.attachments).get()).map((a) => a.filePath).toSet();
		for (final file in await _storage.allFiles()) {
			final relative = '${AttachmentStorage.folderName}/${p.basename(file.path)}';
			if (!known.contains(relative)) await file.delete();
		}
	}

	String _typeOf(String ext) {
		if (ext == '.pdf') return 'pdf';
		if (const ['.jpg', '.jpeg', '.png', '.webp'].contains(ext)) return 'image';
		return 'other';
	}
}