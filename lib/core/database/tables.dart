import 'package:drift/drift.dart';

enum AccountType { bank, digital, cash, wallet }

enum TransactionType { income, expense }

enum TransactionStatus { pending, settled, canceled }

enum Scope { personal, business }

enum PaymentMethod { pix, cash, card, transfer }

class FinancialAccounts extends Table {
	IntColumn get id => integer().autoIncrement()();
	TextColumn get name => text().withLength(min: 1, max: 80)();
	TextColumn get type => textEnum<AccountType>()();
	IntColumn get initialBalance => integer().withDefault(const Constant(0))();
	DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
	BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
}

class Categories extends Table {
	IntColumn get id => integer().autoIncrement()();
	TextColumn get name => text().withLength(min: 1, max: 80)();
	TextColumn get scope => textEnum<Scope>().nullable()();
	TextColumn get type => textEnum<TransactionType>()();
	DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DataClassName('FinancialTransaction')
class Transactions extends Table {
	IntColumn get id => integer().autoIncrement()();
	TextColumn get description => text().withLength(min: 1, max: 200)();
  // ignore: recursive_getters
	IntColumn get amount => integer().check(amount.isBiggerThanValue(0))();
	TextColumn get type => textEnum<TransactionType>()();
	TextColumn get status => text().withDefault(const Constant('pending'))();
	TextColumn get scope => textEnum<Scope>()();
	TextColumn get paymentMethod => textEnum<PaymentMethod>().nullable()();
	IntColumn get categoryId => integer().nullable().references(Categories, #id)();
  IntColumn get accountId => integer().nullable().references(FinancialAccounts, #id)();
	DateTimeColumn get dueDate => dateTime().nullable()();
	DateTimeColumn get settledAt => dateTime().nullable()();
	TextColumn get transferGroupId => text().nullable()();
	DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
	DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
}