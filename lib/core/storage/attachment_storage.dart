import 'dart:io';

import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AttachmentStorage {
	static const folderName = 'attachments';

  Future<void> writeBytes(String relativePath, Uint8List bytes) async {
		final file = File(p.join(await _basePath(), relativePath));
		await file.parent.create(recursive: true);
		await file.writeAsBytes(bytes);
	}

	Future<void> deleteAllExcept(Set<String> keep) async {
		for (final file in await allFiles()) {
			final relative = '$folderName/${p.basename(file.path)}';
			if (!keep.contains(relative)) await file.delete();
		}
	}

	Future<String> saveSafetyBackup(Uint8List bytes) async {
		final folder = Directory(p.join(await _basePath(), 'safety'));
		if (!await folder.exists()) await folder.create(recursive: true);
		final now = DateTime.now();
		String two(int n) => n.toString().padLeft(2, '0');
		final name =
			'antes_da_restauracao_${now.year}-${two(now.month)}-${two(now.day)}_${two(now.hour)}${two(now.minute)}.mfbak';
		final file = File(p.join(folder.path, name));
		await file.writeAsBytes(bytes);
		return file.path;
	}

	Future<String> _basePath() async {
		final dir = await getApplicationSupportDirectory();
		return p.join(dir.path, 'mother_finance');
	}

	Future<String> save(File source, String storedName) async {
		final folder = Directory(p.join(await _basePath(), folderName));
		if (!await folder.exists()) await folder.create(recursive: true);
		await source.copy(p.join(folder.path, storedName));
		return '$folderName/$storedName';
	}

	Future<File> resolve(String relativePath) async {
		return File(p.join(await _basePath(), relativePath));
	}

	Future<void> deleteFile(String relativePath) async {
		final file = await resolve(relativePath);
		if (await file.exists()) await file.delete();
	}

	Future<List<File>> allFiles() async {
		final folder = Directory(p.join(await _basePath(), folderName));
		if (!await folder.exists()) return [];
		return folder.list().where((e) => e is File).cast<File>().toList();
	}
}