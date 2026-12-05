import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [FinancialAccounts, Categories, Transactions, RecurringRules, Attachments, AppUsers])
class AppDatabase extends _$AppDatabase {
	AppDatabase() : super(driftDatabase(name: 'mother_finance'));

	@override
  int get schemaVersion => 8;

	@override
	MigrationStrategy get migration => MigrationStrategy(
		onCreate: (m) async {
			await m.createAll();
			await _seedCategories();
		},
		onUpgrade: (m, from, to) async {
			if (from < 2) {
				await m.addColumn(financialAccounts, financialAccounts.isFavorite);
			}
			if (from < 3) {
				await _seedCategories();
			}
			if (from < 4) {
				await m.alterTable(TableMigration(transactions));
			}
      if (from < 5) {
				await m.addColumn(transactions, transactions.seriesId);
				await m.addColumn(transactions, transactions.installmentNumber);
				await m.addColumn(transactions, transactions.installmentCount);
			}
      if (from < 6) {
				await m.createTable(recurringRules);
			}
      if (from < 7) {
				await m.createTable(attachments);
			}
      if (from < 8) {
				await m.createTable(appUsers);
			}
		},
		beforeOpen: (details) async {
			await customStatement('PRAGMA foreign_keys = ON');
		},
	);

	Future<void> _seedCategories() async {
		const defaults = <(String, TransactionType, Scope?)>[
			('Salário', TransactionType.income, null),
			('Atendimentos', TransactionType.income, Scope.business),
			('Outras receitas', TransactionType.income, null),
			('Alimentação', TransactionType.expense, null),
			('Energia', TransactionType.expense, null),
			('Água', TransactionType.expense, null),
			('Internet', TransactionType.expense, null),
			('Transporte', TransactionType.expense, null),
			('Saúde', TransactionType.expense, null),
			('Compras', TransactionType.expense, null),
			('Parcelas e empréstimos', TransactionType.expense, null),
			('Materiais de trabalho', TransactionType.expense, Scope.business),
			('Outras despesas', TransactionType.expense, null),
		];
		await batch((b) {
			b.insertAll(categories, [
				for (final (name, type, scope) in defaults)
					CategoriesCompanion.insert(name: name, type: type, scope: Value(scope)),
			]);
		});
	}
}