import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../shared/utilities/colors.dart';
import '../../../shared/utilities/money.dart';
import '../../../shared/utilities/month.dart';
import '../../../shared/utilities/scope_filter.dart';
import '../../../shared/widgets/month_selector.dart';
import '../../../shared/widgets/scope_selector.dart';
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
			appBar: AppBar(title: const Text('Painel')),
			body: ListenableBuilder(
				listenable: Listenable.merge([selectedMonth, selectedScope]),
				builder: (context, _) {
					final month = selectedMonth.value;
					final scope = selectedScope.value;
					return StreamBuilder<List<FinancialAccount>>(
						stream: accountsRepository.watchAll(),
						builder: (context, accountsSnapshot) {
							final accounts = (accountsSnapshot.data ?? <FinancialAccount>[])
								.where((a) => a.isActive)
								.toList();
							return StreamBuilder<List<FinancialTransaction>>(
								stream: transactionsRepository.watchAll(),
								builder: (context, snapshot) {
									final s = calculateSummary(
										accounts,
										snapshot.data ?? [],
										month: month,
										scope: scope,
									);
									final titleStyle = Theme.of(context).textTheme.titleMedium;
									return ListView(
										padding: const EdgeInsets.all(16),
										children: [
											MonthSelector(month: month, onChanged: (m) => selectedMonth.value = m),
											const SizedBox(height: 8),
											const ScopeSelector(),
											const SizedBox(height: 8),
											_InfoCard(
												label: 'Saldo geral',
												cents: s.totalBalance,
												color: s.totalBalance >= 0 ? incomeColor : expenseColor,
											),
											Text(
												'O saldo geral e o saldo por conta mostram o dinheiro real, sem filtro.',
												style: Theme.of(context).textTheme.bodySmall,
											),
											const SizedBox(height: 8),
											Text('Fluxo de caixa do mês', style: titleStyle),
											Row(
												children: [
													Expanded(
														child: _InfoCard(label: 'Receitas recebidas', cents: s.received, color: incomeColor),
													),
													Expanded(
														child: _InfoCard(label: 'Despesas pagas', cents: s.paid, color: expenseColor),
													),
												],
											),
											_InfoCard(
												label: 'Resultado do mês',
												cents: s.monthResult,
												color: s.monthResult >= 0 ? incomeColor : expenseColor,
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
											const SizedBox(height: 8),
											Text('Atenção', style: titleStyle),
											Row(
												children: [
													Expanded(
														child: _InfoCard(label: 'Em atraso', cents: s.overdue, color: expenseColor),
													),
													Expanded(
														child: _InfoCard(
															label: 'A vencer (7 dias)',
															cents: s.dueSoon,
															color: Colors.orange.shade800,
														),
													),
												],
											),
											const SizedBox(height: 8),
											Text('Saldo por conta', style: titleStyle),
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