import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../shared/utilities/dates.dart';
import '../../../shared/utilities/month.dart';

DateTime referenceDate(FinancialTransaction t) {
	if (t.status == 'settled') return t.settledAt ?? t.createdAt;
	return t.dueDate ?? t.createdAt;
}

class DashboardSummary {
	const DashboardSummary({
		required this.totalBalance,
		required this.received,
		required this.paid,
		required this.toReceive,
		required this.toPay,
		required this.overdue,
		required this.dueSoon,
		required this.balanceByAccount,
	});

	final int totalBalance;
	final int received;
	final int paid;
	final int toReceive;
	final int toPay;
	final int overdue;
	final int dueSoon;
	final Map<int, int> balanceByAccount;

	int get monthResult => received - paid;
}

DashboardSummary calculateSummary(
	List<FinancialAccount> accounts,
	List<FinancialTransaction> transactions, {
	DateTime? today,
	DateTime? month,
	Scope? scope,
}) {
	final now = today ?? DateTime.now();
	final balances = {for (final a in accounts) a.id: a.initialBalance};
	var received = 0;
	var paid = 0;
	var toReceive = 0;
	var toPay = 0;
	var overdue = 0;
	var dueSoon = 0;

	for (final t in transactions) {
		final isIncome = t.type == TransactionType.income;
		final isTransfer = t.transferGroupId != null;
		final inMonth = month == null || isSameMonth(referenceDate(t), month);
		final inScope = scope == null || t.scope == scope;

		if (t.status == 'settled') {
			final accountId = t.accountId;
			if (accountId != null && balances.containsKey(accountId)) {
				balances[accountId] = balances[accountId]! + (isIncome ? t.amount : -t.amount);
			}
			if (!isTransfer && inMonth && inScope) {
				if (isIncome) {
					received += t.amount;
				} else {
					paid += t.amount;
				}
			}
		} else if (t.status == 'pending' && !isTransfer && inScope) {
			if (inMonth) {
				if (isIncome) {
					toReceive += t.amount;
				} else {
					toPay += t.amount;
				}
			}
			final due = t.dueDate;
			if (!isIncome && due != null) {
				final days = daysUntil(due, from: now);
				if (days < 0) {
					overdue += t.amount;
				} else if (days <= 7) {
					dueSoon += t.amount;
				}
			}
		}
	}

	return DashboardSummary(
		totalBalance: balances.values.fold(0, (sum, v) => sum + v),
		received: received,
		paid: paid,
		toReceive: toReceive,
		toPay: toPay,
		overdue: overdue,
		dueSoon: dueSoon,
		balanceByAccount: balances,
	);
}

class CategoryTotal {
	const CategoryTotal(this.name, this.cents);

	final String name;
	final int cents;
}

List<CategoryTotal> expensesByCategory(
	List<FinancialTransaction> transactions,
	Map<int, String> categoryNames, {
	required DateTime month,
	Scope? scope,
}) {
	final totals = <String, int>{};
	for (final t in transactions) {
		if (t.status != 'settled' ||
				t.type != TransactionType.expense ||
				t.transferGroupId != null) {
			continue;
		}
		if (!isSameMonth(referenceDate(t), month)) continue;
		if (scope != null && t.scope != scope) continue;
		final name = categoryNames[t.categoryId] ?? 'Sem categoria';
		totals[name] = (totals[name] ?? 0) + t.amount;
	}
	return [for (final e in totals.entries) CategoryTotal(e.key, e.value)]
		..sort((a, b) => b.cents.compareTo(a.cents));
}