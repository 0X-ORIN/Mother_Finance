import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';

class CategoriesRepository {
	CategoriesRepository(this._db);

	final AppDatabase _db;

	Stream<List<Category>> watchAll() {
		return (_db.select(_db.categories)
					..orderBy([
						(t) => OrderingTerm(expression: t.type),
						(t) => OrderingTerm(expression: t.name),
					]))
				.watch();
	}

	Future<int> create({
		required String name,
		required TransactionType type,
		Scope? scope,
	}) {
		return _db.into(_db.categories).insert(
					CategoriesCompanion.insert(name: name, type: type, scope: Value(scope)),
				);
	}

	Future<void> update(
		Category category, {
		required String name,
		required TransactionType type,
		required Scope? scope,
	}) {
		return (_db.update(_db.categories)..where((t) => t.id.equals(category.id)))
				.write(CategoriesCompanion(
			name: Value(name),
			type: Value(type),
			scope: Value(scope),
		));
	}

	Future<void> delete(Category category) {
		return _db.transaction(() async {
			await (_db.update(_db.transactions)
						..where((t) => t.categoryId.equals(category.id)))
					.write(const TransactionsCompanion(categoryId: Value(null)));
			await (_db.delete(_db.categories)
						..where((t) => t.id.equals(category.id)))
					.go();
		});
	}
}