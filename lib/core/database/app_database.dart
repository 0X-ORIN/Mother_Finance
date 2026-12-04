import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [FinancialAccounts, Categories, Transactions])
class AppDatabase extends _$AppDatabase {
	AppDatabase() : super(driftDatabase(name: 'mother_finance'));

		@override
	int get schemaVersion => 2;

	@override
	MigrationStrategy get migration => MigrationStrategy(
		onCreate: (m) => m.createAll(),
		onUpgrade: (m, from, to) async {
			if (from < 2) {
				await m.addColumn(financialAccounts, financialAccounts.isFavorite);
			}
		},
		beforeOpen: (details) async {
			await customStatement('PRAGMA foreign_keys = ON');
		},
	);
}