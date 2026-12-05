import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../security/password_hasher.dart';

class BackupPasswordException implements Exception {
	@override
	String toString() => 'Senha incorreta ou arquivo de backup danificado.';
}

class BackupFormatException implements Exception {
	BackupFormatException(this.message);

	final String message;

	@override
	String toString() => message;
}

class BackupCrypto {
	static const formatVersion = 1;
	static const _magic = [0x4D, 0x46, 0x42, 0x41, 0x4B];
	static const _saltLength = 16;
	static const _headerLength = 5 + 1 + _saltLength;

	final _cipher = AesGcm.with256bits();
	final _kdf = Argon2id(
		parallelism: PasswordHasher.parallelism,
		memory: PasswordHasher.memory,
		iterations: PasswordHasher.iterations,
		hashLength: 32,
	);

	Future<Uint8List> encrypt(List<int> plain, String password) async {
		final random = Random.secure();
		final salt = List<int>.generate(_saltLength, (_) => random.nextInt(256));
		final header = Uint8List.fromList([..._magic, formatVersion, ...salt]);
		final key = await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
		final box = await _cipher.encrypt(plain, secretKey: key, aad: header);
		return Uint8List.fromList([...header, ...box.concatenation()]);
	}

	Future<Uint8List> decrypt(Uint8List data, String password) async {
		if (data.length < _headerLength + 12 + 16 || !_hasMagic(data)) {
			throw BackupFormatException('Este arquivo não é um backup do Mother Finance.');
		}
		if (data[5] != formatVersion) {
			throw BackupFormatException('Versão de backup não suportada (${data[5]}).');
		}
		final header = data.sublist(0, _headerLength);
		final salt = data.sublist(6, _headerLength);
		final key = await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
		final box = SecretBox.fromConcatenation(
			data.sublist(_headerLength),
			nonceLength: 12,
			macLength: 16,
		);
		try {
			final plain = await _cipher.decrypt(box, secretKey: key, aad: header);
			return Uint8List.fromList(plain);
		} on SecretBoxAuthenticationError {
			throw BackupPasswordException();
		}
	}

	bool _hasMagic(Uint8List data) {
		for (var i = 0; i < _magic.length; i++) {
			if (data[i] != _magic[i]) return false;
		}
		return true;
	}
}