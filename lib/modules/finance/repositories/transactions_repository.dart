import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import 'package:uuid/uuid.dart';

class TransactionsRepository {
	TransactionsRepository(this._db);

	final AppDatabase _db;

  Future<int> create({
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required bool settled,
		int? accountId,
		DateTime? dueDate,
		int? categoryId,
	}) {
		return _db.into(_db.transactions).insert(
					TransactionsCompanion.insert(
						description: description,
						amount: amount,
						type: type,
						scope: scope,
						accountId: Value(accountId),
						categoryId: Value(categoryId),
						dueDate: Value(dueDate),
						status: Value(settled ? 'settled' : 'pending'),
						settledAt: Value(settled ? DateTime.now() : null),
					),
				);
	}

	Future<void> update(
		int id, {
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required int? accountId,
		required int? categoryId,
		required DateTime? dueDate,
		required DateTime? settledAt,
	}) {
		return (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
			TransactionsCompanion(
				description: Value(description),
				amount: Value(amount),
				type: Value(type),
				scope: Value(scope),
				accountId: Value(accountId),
				categoryId: Value(categoryId),
				dueDate: Value(dueDate),
				status: Value(settledAt != null ? 'settled' : 'pending'),
				settledAt: Value(settledAt),
				updatedAt: Value(DateTime.now()),
			),
		);
	}

	Future<void> settle(int id, {required int accountId}) {
		return (_db.update(_db.transactions)..where((t) => t.id.equals(id))).write(
			TransactionsCompanion(
				accountId: Value(accountId),
				status: const Value('settled'),
				settledAt: Value(DateTime.now()),
				updatedAt: Value(DateTime.now()),
			),
		);
	}

  Future<void> cancel(int id) async {
		final row = await (_db.select(_db.transactions)..where((t) => t.id.equals(id))).getSingle();
		final groupId = row.transferGroupId;
		await (_db.update(_db.transactions)
					..where((t) => groupId == null ? t.id.equals(id) : t.transferGroupId.equals(groupId)))
				.write(TransactionsCompanion(
			status: const Value('canceled'),
			updatedAt: Value(DateTime.now()),
		));
	}

	Future<void> delete(int id) async {
		final row = await (_db.select(_db.transactions)..where((t) => t.id.equals(id))).getSingle();
		final groupId = row.transferGroupId;
		await (_db.delete(_db.transactions)
					..where((t) => groupId == null ? t.id.equals(id) : t.transferGroupId.equals(groupId)))
				.go();
	}

	Future<void> createTransfer({
		required int fromAccountId,
		required int toAccountId,
		required String fromName,
		required String toName,
		required int amount,
	}) {
		final groupId = const Uuid().v4();
		final now = DateTime.now();
		return _db.transaction(() async {
			await _db.into(_db.transactions).insert(
						TransactionsCompanion.insert(
							description: 'Transferência para $toName',
							amount: amount,
							type: TransactionType.expense,
							scope: Scope.personal,
							accountId: Value(fromAccountId),
							status: const Value('settled'),
							settledAt: Value(now),
							transferGroupId: Value(groupId),
						),
					);
			await _db.into(_db.transactions).insert(
						TransactionsCompanion.insert(
							description: 'Transferência de $fromName',
							amount: amount,
							type: TransactionType.income,
							scope: Scope.personal,
							accountId: Value(toAccountId),
							status: const Value('settled'),
							settledAt: Value(now),
							transferGroupId: Value(groupId),
						),
					);
		});
	}

	Future<int> countByAccount(int accountId) async {
		final rows = await (_db.select(_db.transactions)
					..where((t) => t.accountId.equals(accountId)))
				.get();
		return rows.length;
	}

	Stream<List<FinancialTransaction>> watchAll() {
		return (_db.select(_db.transactions)
					..orderBy([
						(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc),
					]))
				.watch();
	}
}