import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import 'package:uuid/uuid.dart';
import '../../../shared/utilities/dates.dart';

class TransactionsRepository {
	TransactionsRepository(this._db);

	final AppDatabase _db;

	Future<void> createSeries({
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required DateTime firstDueDate,
		required int count,
		int? accountId,
		int? categoryId,
	}) {
		final seriesId = const Uuid().v4();
		return _db.transaction(() async {
			for (var i = 0; i < count; i++) {
				await _db.into(_db.transactions).insert(
							TransactionsCompanion.insert(
								description: description,
								amount: amount,
								type: type,
								scope: scope,
								accountId: Value(accountId),
								categoryId: Value(categoryId),
								dueDate: Value(addMonthsClamped(firstDueDate, i)),
								seriesId: Value(seriesId),
								installmentNumber: Value(i + 1),
								installmentCount: Value(count),
							),
						);
			}
		});
	}

	Future<void> createRecurring({
		required String description,
		required int amount,
		required TransactionType type,
		required Scope scope,
		required DateTime firstDueDate,
	}) async {
		await _db.into(_db.recurringRules).insert(
					RecurringRulesCompanion.insert(
						id: const Uuid().v4(),
						description: description,
						amount: amount,
						type: type,
						scope: scope,
						startDate: DateTime(firstDueDate.year, firstDueDate.month, firstDueDate.day),
					),
				);
		await generateRecurring();
	}

	Future<void> generateRecurring({int monthsAhead = 12}) async {
		final now = DateTime.now();
		final horizon = DateTime(now.year, now.month + monthsAhead + 1, 0);
		final rules = await (_db.select(_db.recurringRules)
					..where((r) => r.endedAt.isNull()))
				.get();
		final categories = await _db.select(_db.categories).get();

		await _db.transaction(() async {
			for (final rule in rules) {
				final categoryId = categories
					.where(
						(c) =>
							c.type == rule.type &&
							(c.scope == null || c.scope == rule.scope) &&
							c.name.toLowerCase() == rule.description.toLowerCase(),
					)
					.firstOrNull
					?.id;

				var i = rule.generatedCount;
				while (i < 600 && !addMonthsClamped(rule.startDate, i).isAfter(horizon)) {
					await _db.into(_db.transactions).insert(
								TransactionsCompanion.insert(
									description: rule.description,
									amount: rule.amount,
									type: rule.type,
									scope: rule.scope,
									categoryId: Value(categoryId),
									dueDate: Value(addMonthsClamped(rule.startDate, i)),
									seriesId: Value(rule.id),
									installmentNumber: Value(i + 1),
								),
							);
					i++;
				}
				if (i != rule.generatedCount) {
					await (_db.update(_db.recurringRules)..where((r) => r.id.equals(rule.id)))
							.write(RecurringRulesCompanion(generatedCount: Value(i)));
				}
			}
		});
	}

	Future<void> deleteSeriesFrom(FinancialTransaction t) async {
		final seriesId = t.seriesId;
		final from = t.installmentNumber;
		if (seriesId == null || from == null) {
			await delete(t.id);
			return;
		}
		await _db.transaction(() async {
			await (_db.delete(_db.transactions)
						..where((x) =>
							x.seriesId.equals(seriesId) &
							x.installmentNumber.isBiggerOrEqualValue(from) &
							x.status.equals('pending')))
					.go();
			await (_db.update(_db.recurringRules)..where((r) => r.id.equals(seriesId)))
					.write(RecurringRulesCompanion(endedAt: Value(DateTime.now())));
		});
	}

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