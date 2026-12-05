import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class PasswordHasher {
	static const memory = 19456;
	static const iterations = 2;
	static const parallelism = 1;
	static const hashLength = 32;
	static const kdfParams = 'argon2id;m=19456;t=2;p=1';

	final _algorithm = Argon2id(
		parallelism: parallelism,
		memory: memory,
		iterations: iterations,
		hashLength: hashLength,
	);

	List<int> newSalt() {
		final random = Random.secure();
		return List<int>.generate(16, (_) => random.nextInt(256));
	}

	Future<String> hash(String password, List<int> salt) async {
		final key = await _algorithm.deriveKeyFromPassword(password: password, nonce: salt);
		return base64Encode(await key.extractBytes());
	}

	Future<bool> verify(String password, String saltBase64, String expectedBase64) async {
		final actual = await hash(password, base64Decode(saltBase64));
		return _constantTimeEquals(base64Decode(actual), base64Decode(expectedBase64));
	}

	bool _constantTimeEquals(List<int> a, List<int> b) {
		if (a.length != b.length) return false;
		var diff = 0;
		for (var i = 0; i < a.length; i++) {
			diff |= a[i] ^ b[i];
		}
		return diff == 0;
	}
}