import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';

class AccountsRepository {
	AccountsRepository(this._db);

	final AppDatabase _db;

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