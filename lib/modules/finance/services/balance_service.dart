import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';

class DashboardSummary {
	const DashboardSummary({
		required this.totalBalance,
		required this.received,
		required this.paid,
		required this.toReceive,
		required this.toPay,
		required this.balanceByAccount,
	});

	final int totalBalance;
	final int received;
	final int paid;
	final int toReceive;
	final int toPay;
	final Map<int, int> balanceByAccount;
}

DashboardSummary calculateSummary(
	List<FinancialAccount> accounts,
	List<FinancialTransaction> transactions,
) {
	final balances = {for (final a in accounts) a.id: a.initialBalance};
	var received = 0;
	var paid = 0;
	var toReceive = 0;
	var toPay = 0;

	for (final t in transactions) {
		final isIncome = t.type == TransactionType.income;
		final isTransfer = t.transferGroupId != null;

		if (t.status == 'settled') {
			if (balances.containsKey(t.accountId)) {
				balances[t.accountId] = balances[t.accountId]! + (isIncome ? t.amount : -t.amount);
			}
			if (!isTransfer) {
				if (isIncome) {
					received += t.amount;
				} else {
					paid += t.amount;
				}
			}
		} else if (t.status == 'pending' && !isTransfer) {
			if (isIncome) {
				toReceive += t.amount;
			} else {
				toPay += t.amount;
			}
		}
	}

	return DashboardSummary(
		totalBalance: balances.values.fold(0, (sum, v) => sum + v),
		received: received,
		paid: paid,
		toReceive: toReceive,
		toPay: toPay,
		balanceByAccount: balances,
	);
}