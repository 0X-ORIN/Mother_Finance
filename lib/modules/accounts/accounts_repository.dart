import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';

class AccountsRepository {
	AccountsRepository(this._db);

	final AppDatabase _db;

	Future<void> archive(FinancialAccount account) {
		return (_db.update(_db.financialAccounts)
					..where((t) => t.id.equals(account.id)))
				.write(const FinancialAccountsCompanion(isActive: Value(false)));
	}

	Future<void> update(
		FinancialAccount account, {
		required String name,
		required AccountType type,
		required int initialBalance,
	}) {
		return (_db.update(_db.financialAccounts)
					..where((t) => t.id.equals(account.id)))
				.write(FinancialAccountsCompanion(
			name: Value(name),
			type: Value(type),
			initialBalance: Value(initialBalance),
		));
	}

	Future<void> deletePermanently(FinancialAccount account) {
		return _db.transaction(() async {
			final transfers = await (_db.select(_db.transactions)
						..where((t) => t.accountId.equals(account.id) & t.transferGroupId.isNotNull()))
					.get();
			final groupIds = transfers.map((t) => t.transferGroupId!).toSet();
			if (groupIds.isNotEmpty) {
				await (_db.delete(_db.transactions)
							..where((t) => t.transferGroupId.isIn(groupIds)))
						.go();
			}
			await (_db.delete(_db.transactions)
						..where((t) => t.accountId.equals(account.id)))
					.go();
			await (_db.delete(_db.financialAccounts)
						..where((t) => t.id.equals(account.id)))
					.go();
		});
	}

	Future<void> restore(FinancialAccount account) {
		return (_db.update(_db.financialAccounts)
					..where((t) => t.id.equals(account.id)))
				.write(const FinancialAccountsCompanion(isActive: Value(true)));
	}

  Stream<List<FinancialAccount>> watchAll() {
  return (_db.select(_db.financialAccounts)
        ..orderBy([
          (t) => OrderingTerm(expression: t.isFavorite, mode: OrderingMode.desc),
          (t) => OrderingTerm(expression: t.name),
        ]))
      .watch();
	}

	Future<void> toggleFavorite(FinancialAccount account) {
		return (_db.update(_db.financialAccounts)
					..where((t) => t.id.equals(account.id)))
				.write(FinancialAccountsCompanion(
			isFavorite: Value(!account.isFavorite),
		));
	}

	Future<int> create({
		required String name,
		required AccountType type,
		required int initialBalance,
	}) {
		return _db.into(_db.financialAccounts).insert(
					FinancialAccountsCompanion.insert(
						name: name,
						type: type,
						initialBalance: Value(initialBalance),
					),
				);
	}
}