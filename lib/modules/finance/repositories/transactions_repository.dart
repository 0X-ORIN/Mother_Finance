import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';

class TransactionsRepository {
	TransactionsRepository(this._db);

	final AppDatabase _db;

	Stream<List<FinancialTransaction>> watchAll() {
		return (_db.select(_db.transactions)
					..orderBy([
						(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
					]))
				.watch();
	}

	Future<int> create({
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required int accountId,
		required bool settled,
	}) {
		return _db.into(_db.transactions).insert(
					TransactionsCompanion.insert(
						description: description,
						amount: amount,
						type: type,
						scope: scope,
						accountId: accountId,
						status: Value(settled ? 'settled' : 'pending'),
						settledAt: Value(settled ? DateTime.now() : null),
					),
				);
	}
}