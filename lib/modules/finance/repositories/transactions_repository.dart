import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';

class TransactionsRepository {
	TransactionsRepository(this._db);

	final AppDatabase _db;

  Future<void> update(
		int id, {
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required int accountId,
		required DateTime? settledAt,
	}) {
		return (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
			TransactionsCompanion(
				description: Value(description),
				amount: Value(amount),
				type: Value(type),
				scope: Value(scope),
				accountId: Value(accountId),
				status: Value(settledAt != null ? 'settled' : 'pending'),
				settledAt: Value(settledAt),
				updatedAt: Value(DateTime.now()),
			),
		);
	}

  Future<void> delete(int id) {
		return (_db.delete(_db.transactions)..where((t) => t.id.equals(id))).go();
	}

	Future<int> countByAccount(int accountId) async {
		final rows = await (_db.select(_db.transactions)
					..where((t) => t.accountId.equals(accountId)))
				.get();
		return rows.length;
	}

	Future<void> cancel(int id) {
		return (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
			TransactionsCompanion(
				status: const Value('canceled'),
				updatedAt: Value(DateTime.now()),
			),
		);
	}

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