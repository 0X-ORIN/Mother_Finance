import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart' hide Sha256;
import 'package:cryptography/cryptography.dart';

import '../database/app_database.dart';
import '../storage/attachment_storage.dart';
import 'backup_crypto.dart';

class BackupSummary {
	const BackupSummary({
		required this.createdAt,
		required this.counts,
		required this.missingAttachments,
		required this.sizeBytes,
	});

	final DateTime createdAt;
	final Map<String, int> counts;
	final List<String> missingAttachments;
	final int sizeBytes;
}

class BackupResult {
	const BackupResult(this.bytes, this.summary);

	final Uint8List bytes;
	final BackupSummary summary;
}

class RestoreResult {
	const RestoreResult({
		required this.counts,
		required this.skippedAttachments,
		this.safetyBackupPath,
	});

	final Map<String, int> counts;
	final int skippedAttachments;
	final String? safetyBackupPath;
}

class BackupContents {
	const BackupContents({required this.manifest, required this.files});

	final Map<String, dynamic> manifest;
	final Map<String, Uint8List> files;

	List<dynamic> table(String name) {
		final bytes = files['data/$name.json'];
		if (bytes == null) return [];
		return jsonDecode(utf8.decode(bytes)) as List<dynamic>;
	}
}

class BackupService {
	BackupService(this._db, this._storage, {this.appVersion = '0.1.0'});

	final AppDatabase _db;
	final AttachmentStorage _storage;
	final String appVersion;
	final _crypto = BackupCrypto();

	Future<BackupResult> createBackup(String password) async {
		final accounts = await _db.select(_db.financialAccounts).get();
		final categories = await _db.select(_db.categories).get();
		final transactions = await _db.select(_db.transactions).get();
		final rules = await _db.select(_db.recurringRules).get();
		final attachments = await _db.select(_db.attachments).get();
		final user = await (_db.select(_db.appUsers)..limit(1)).getSingleOrNull();

		final files = <String, Uint8List>{
			'data/accounts.json': _json([for (final a in accounts) a.toJson()]),
			'data/categories.json': _json([for (final c in categories) c.toJson()]),
			'data/transactions.json': _json([for (final t in transactions) t.toJson()]),
			'data/recurring_rules.json': _json([for (final r in rules) r.toJson()]),
			'data/attachments.json': _json([for (final a in attachments) a.toJson()]),
			'data/settings.json': _json({'userName': user?.name}),
		};

		final missing = <String>[];
		for (final a in attachments) {
			final file = await _storage.resolve(a.filePath);
			if (await file.exists()) {
				files[a.filePath] = await file.readAsBytes();
			} else {
				missing.add(a.fileName);
			}
		}

		final hashes = <String, String>{};
		for (final entry in files.entries) {
			hashes[entry.key] = await _sha256(entry.value);
		}

		final createdAt = DateTime.now().toUtc();
		final counts = <String, int>{
			'accounts': accounts.length,
			'categories': categories.length,
			'transactions': transactions.length,
			'recurringRules': rules.length,
			'attachments': attachments.length - missing.length,
		};
		final manifest = <String, dynamic>{
			'format': 'mfbak',
			'formatVersion': BackupCrypto.formatVersion,
			'appVersion': appVersion,
			'schemaVersion': _db.schemaVersion,
			'createdAt': createdAt.toIso8601String(),
			'counts': counts,
			'missingAttachments': missing,
			'files': hashes,
		};

    Future<Map<String, int>> currentCounts() async {
		return {
			'accounts': (await _db.select(_db.financialAccounts).get()).length,
			'categories': (await _db.select(_db.categories).get()).length,
			'transactions': (await _db.select(_db.transactions).get()).length,
			'recurringRules': (await _db.select(_db.recurringRules).get()).length,
			'attachments': (await _db.select(_db.attachments).get()).length,
		};
	}

	Future<RestoreResult> restore(BackupContents contents, String password) async {
		final backupSchema = contents.manifest['schemaVersion'];
		if (backupSchema != _db.schemaVersion) {
			throw BackupFormatException(
				'Este backup foi feito com outra versão do banco ($backupSchema) e o app está na ${_db.schemaVersion}. Ainda não há conversão entre versões.',
			);
		}

		String? safetyPath;
		final before = await currentCounts();
		if (before.values.any((v) => v > 0)) {
			final safety = await createBackup(password);
			safetyPath = await _storage.saveSafetyBackup(safety.bytes);
		}

		final attachmentRows = [
			for (final j in contents.table('attachments')) j as Map<String, dynamic>,
		];
		final restorable = <Map<String, dynamic>>[];
		for (final row in attachmentRows) {
			final path = row['filePath'] as String;
			if (path.startsWith('${AttachmentStorage.folderName}/') && contents.files.containsKey(path)) {
				restorable.add(row);
			}
		}
		for (final row in restorable) {
			final path = row['filePath'] as String;
			await _storage.writeBytes(path, contents.files[path]!);
		}

		await _db.transaction(() async {
			await _db.delete(_db.attachments).go();
			await _db.delete(_db.transactions).go();
			await _db.delete(_db.recurringRules).go();
			await _db.delete(_db.categories).go();
			await _db.delete(_db.financialAccounts).go();

			await _db.batch((b) {
				b.insertAll(_db.financialAccounts, [
					for (final j in contents.table('accounts'))
						FinancialAccount.fromJson(j as Map<String, dynamic>).toCompanion(true),
				]);
				b.insertAll(_db.categories, [
					for (final j in contents.table('categories'))
						Category.fromJson(j as Map<String, dynamic>).toCompanion(true),
				]);
				b.insertAll(_db.transactions, [
					for (final j in contents.table('transactions'))
						FinancialTransaction.fromJson(j as Map<String, dynamic>).toCompanion(true),
				]);
				b.insertAll(_db.recurringRules, [
					for (final j in contents.table('recurring_rules'))
						RecurringRule.fromJson(j as Map<String, dynamic>).toCompanion(true),
				]);
				b.insertAll(_db.attachments, [
					for (final j in restorable) Attachment.fromJson(j).toCompanion(true),
				]);
			});
		});

		await _storage.deleteAllExcept({for (final j in restorable) j['filePath'] as String});

		return RestoreResult(
			counts: await currentCounts(),
			skippedAttachments: attachmentRows.length - restorable.length,
			safetyBackupPath: safetyPath,
		);
	}

		final archive = Archive();
		archive.addFile(ArchiveFile.bytes('manifest.json', _json(manifest)));
		for (final entry in files.entries) {
			archive.addFile(ArchiveFile.bytes(entry.key, entry.value));
		}
    final zipped = ZipEncoder().encode(archive);

		final bytes = await _crypto.encrypt(zipped, password);

		await readBackup(bytes, password);

		return BackupResult(
			bytes,
			BackupSummary(
				createdAt: createdAt.toLocal(),
				counts: counts,
				missingAttachments: missing,
				sizeBytes: bytes.length,
			),
		);
	}

	Future<BackupContents> readBackup(Uint8List fileBytes, String password) async {
		final zipped = await _crypto.decrypt(fileBytes, password);

		final Archive archive;
		try {
			archive = ZipDecoder().decodeBytes(zipped);
		} catch (_) {
			throw BackupFormatException('O conteúdo do backup está danificado.');
		}

		final files = <String, Uint8List>{};
		for (final f in archive) {
			if (!f.isFile) continue;
			final name = f.name;
			if (name.contains('..') || name.startsWith('/') || name.contains('\\')) {
				throw BackupFormatException('Backup com nome de arquivo inválido: $name');
			}
			files[name] = Uint8List.fromList(f.content as List<int>);
		}

		final manifestBytes = files.remove('manifest.json');
		if (manifestBytes == null) {
			throw BackupFormatException('O backup não tem manifesto.');
		}
		final manifest = jsonDecode(utf8.decode(manifestBytes)) as Map<String, dynamic>;
		if (manifest['format'] != 'mfbak') {
			throw BackupFormatException('Formato de backup desconhecido.');
		}

		final hashes = (manifest['files'] as Map).cast<String, String>();
		for (final entry in hashes.entries) {
			final bytes = files[entry.key];
			if (bytes == null) {
				throw BackupFormatException('Arquivo ausente no backup: ${entry.key}');
			}
			if (await _sha256(bytes) != entry.value) {
				throw BackupFormatException('Arquivo alterado ou corrompido: ${entry.key}');
			}
		}

		return BackupContents(manifest: manifest, files: files);
	}

	Uint8List _json(Object value) => Uint8List.fromList(utf8.encode(jsonEncode(value)));

	Future<String> _sha256(List<int> data) async {
		final hash = await Sha256().hash(data);
		return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
	}
}