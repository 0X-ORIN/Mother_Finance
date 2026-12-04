import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utilities/colors.dart';
import '../../../shared/utilities/money.dart';
import '../../accounts/accounts_repository.dart';
import '../repositories/transactions_repository.dart';
import '../services/balance_service.dart';

class DashboardScreen extends StatelessWidget {
	const DashboardScreen({
		super.key,
		required this.accountsRepository,
		required this.transactionsRepository,
	});

	final AccountsRepository accountsRepository;
	final TransactionsRepository transactionsRepository;

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(title: const Text('Resumo')),
			body: StreamBuilder<List<FinancialAccount>>(
				stream: accountsRepository.watchAll(),
				builder: (context, accountsSnapshot) {
					final accounts = (accountsSnapshot.data ?? <FinancialAccount>[])
						.where((a) => a.isActive)
						.toList();
					return StreamBuilder<List<FinancialTransaction>>(
						stream: transactionsRepository.watchAll(),
						builder: (context, snapshot) {
							final s = calculateSummary(accounts, snapshot.data ?? []);
							return ListView(
								padding: const EdgeInsets.all(16),
								children: [
									_InfoCard(
										label: 'Saldo geral',
										cents: s.totalBalance,
										color: s.totalBalance >= 0 ? incomeColor : expenseColor,
									),
									Row(
										children: [
											Expanded(
												child: _InfoCard(label: 'Recebido', cents: s.received, color: incomeColor),
											),
											Expanded(
												child: _InfoCard(label: 'Pago', cents: s.paid, color: expenseColor),
											),
										],
									),
									Row(
										children: [
											Expanded(
												child: _InfoCard(label: 'A receber', cents: s.toReceive, color: incomeColor),
											),
											Expanded(
												child: _InfoCard(label: 'A pagar', cents: s.toPay, color: expenseColor),
											),
										],
									),
									const SizedBox(height: 16),
									Text('Saldo por conta', style: Theme.of(context).textTheme.titleMedium),
									for (final a in accounts)
										ListTile(
											title: Text(a.name),
											trailing: Text(
												formatCents(s.balanceByAccount[a.id] ?? 0),
												style: TextStyle(
													fontWeight: FontWeight.bold,
													color: (s.balanceByAccount[a.id] ?? 0) >= 0
														? incomeColor
														: expenseColor,
												),
											),
										),
								],
							);
						},
					);
				},
			),
		);
	}
}

class _InfoCard extends StatelessWidget {
	const _InfoCard({required this.label, required this.cents, required this.color});

	final String label;
	final int cents;
	final Color color;

	@override
	Widget build(BuildContext context) {
		return Card(
			child: Padding(
				padding: const EdgeInsets.all(16),
				child: Column(
					crossAxisAlignment: CrossAxisAlignment.start,
					children: [
						Text(label),
						const SizedBox(height: 4),
						Text(
							formatCents(cents),
							style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
						),
					],
				),
			),
		);
	}
}