import 'dart:convert';

import '../database/app_database.dart';
import 'password_hasher.dart';

class AuthRepository {
	AuthRepository(this._db, this._hasher);

	final AppDatabase _db;
	final PasswordHasher _hasher;

	Future<AppUser?> currentUser() {
		return (_db.select(_db.appUsers)..limit(1)).getSingleOrNull();
	}

	Future<void> createUser(String name, String password) async {
		final salt = _hasher.newSalt();
		final hash = await _hasher.hash(password, salt);
		await _db.into(_db.appUsers).insert(
					AppUsersCompanion.insert(
						name: name,
						passwordHash: hash,
						salt: base64Encode(salt),
						kdfParams: PasswordHasher.kdfParams,
					),
				);
	}

	Future<bool> verify(String password) async {
		final user = await currentUser();
		if (user == null) return false;
		return _hasher.verify(password, user.salt, user.passwordHash);
	}
}