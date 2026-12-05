import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../shared/utilities/colors.dart';
import '../../../shared/utilities/money.dart';
import '../../../shared/utilities/month.dart';
import '../../../shared/utilities/scope_filter.dart';
import '../../../shared/widgets/month_selector.dart';
import '../../../shared/widgets/scope_selector.dart';
import '../../accounts/accounts_repository.dart';
import '../../categories/categories_repository.dart';
import '../repositories/transactions_repository.dart';
import '../../../core/backup/backup_service.dart';
import '../../backup/backup_screen.dart';
import '../services/balance_service.dart';

class DashboardScreen extends StatelessWidget {
	const DashboardScreen({
		super.key,
		required this.accountsRepository,
		required this.transactionsRepository,
		required this.categoriesRepository,
    required this.backupService,
    required this.onLock,
	});

	final AccountsRepository accountsRepository;
	final TransactionsRepository transactionsRepository;
	final CategoriesRepository categoriesRepository;
  final BackupService backupService;
  final VoidCallback onLock;

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(
				title: const Text('Painel'),
				actions: [
          IconButton(
						tooltip: 'Bloquear agora',
						icon: const Icon(Icons.lock_outline),
						onPressed: onLock,
					),
          IconButton(
						tooltip: 'Backup',
						icon: const Icon(Icons.backup_outlined),
						onPressed: () => Navigator.push(
							context,
							MaterialPageRoute(builder: (_) => BackupScreen(service: backupService)),
						),
					),
					IconButton(
						tooltip: 'Sobre',
						icon: const Icon(Icons.info_outline),
						onPressed: () => showAboutDialog(
							context: context,
							applicationName: 'Mother Finance',
							applicationVersion: '0.1.0',
							applicationIcon: const Icon(Icons.savings_outlined, size: 40),
							applicationLegalese: '© 2026 ØRIN System',
							children: const [
								Padding(
									padding: EdgeInsets.only(top: 16),
									child: Text('Feito com carinho por ØRIN System ♥'),
								),
							],
						),
					),
				],
			),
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
								builder: (context, txSnapshot) {
									return StreamBuilder<List<Category>>(
										stream: categoriesRepository.watchAll(),
										builder: (context, catSnapshot) {
											final transactions = txSnapshot.data ?? <FinancialTransaction>[];
											final s = calculateSummary(
												accounts,
												transactions,
												month: month,
												scope: scope,
											);
											final categoryNames = {
												for (final c in catSnapshot.data ?? <Category>[]) c.id: c.name,
											};
											final byCategory = expensesByCategory(
												transactions,
												categoryNames,
												month: month,
												scope: scope,
											);
											return Center(
												child: ConstrainedBox(
													constraints: const BoxConstraints(maxWidth: 760),
													child: ListView(
														padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
														children: [
															MonthSelector(
																month: month,
																onChanged: (m) => selectedMonth.value = m,
															),
															const SizedBox(height: 4),
															const ScopeSelector(),
															const SizedBox(height: 16),
															_HeroCard(balance: s.totalBalance, monthResult: s.monthResult),
															const SizedBox(height: 8),
															Row(
																children: [
																	Expanded(
																		child: _StatCard(
																			label: 'Receitas recebidas',
																			cents: s.received,
																			color: incomeColor,
																			icon: Icons.arrow_downward,
																		),
																	),
																	const SizedBox(width: 8),
																	Expanded(
																		child: _StatCard(
																			label: 'Despesas pagas',
																			cents: s.paid,
																			color: expenseColor,
																			icon: Icons.arrow_upward,
																		),
																	),
																],
															),
															Row(
																children: [
																	Expanded(
																		child: _StatCard(
																			label: 'A receber',
																			cents: s.toReceive,
																			color: incomeColor,
																			icon: Icons.schedule,
																		),
																	),
																	const SizedBox(width: 8),
																	Expanded(
																		child: _StatCard(
																			label: 'A pagar',
																			cents: s.toPay,
																			color: expenseColor,
																			icon: Icons.event_note,
																		),
																	),
																],
															),
															if (s.overdue > 0 || s.dueSoon > 0)
																_AlertBanner(overdue: s.overdue, dueSoon: s.dueSoon),
															const _SectionTitle('Despesas por categoria'),
															_CategoryBars(items: byCategory),
															const _SectionTitle('Saldo por conta'),
															_AccountList(accounts: accounts, balances: s.balanceByAccount),
															Padding(
																padding: const EdgeInsets.only(top: 8, left: 4),
																child: Text(
																	'O saldo geral e o saldo por conta mostram o dinheiro real, sem filtro de mês ou escopo.',
																	style: Theme.of(context).textTheme.bodySmall,
																),
															),
                              Padding(
																padding: const EdgeInsets.only(top: 28),
																child: Center(
																	child: Text(
																		'ØRIN System',
																		style: TextStyle(
																			letterSpacing: 4,
																			fontWeight: FontWeight.w700,
																			color: Theme.of(context).colorScheme.outline,
																		),
																	),
																),
															),
														],
													),
												),
											);
										},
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

class _SectionTitle extends StatelessWidget {
	const _SectionTitle(this.text);

	final String text;

	@override
	Widget build(BuildContext context) {
		return Padding(
			padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
			child: Text(
				text,
				style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
			),
		);
	}
}

class _HeroCard extends StatelessWidget {
	const _HeroCard({required this.balance, required this.monthResult});

	final int balance;
	final int monthResult;

	@override
	Widget build(BuildContext context) {
		final scheme = Theme.of(context).colorScheme;
		final positive = monthResult >= 0;
		return Container(
			padding: const EdgeInsets.all(24),
			decoration: BoxDecoration(
				borderRadius: BorderRadius.circular(28),
				gradient: LinearGradient(
					begin: Alignment.topLeft,
					end: Alignment.bottomRight,
					colors: [scheme.primary, scheme.tertiary],
				),
			),
			child: Column(
				crossAxisAlignment: CrossAxisAlignment.start,
				children: [
					Text(
						'Saldo geral',
						style: TextStyle(color: scheme.onPrimary.withValues(alpha: 0.8), fontSize: 15),
					),
					const SizedBox(height: 4),
					FittedBox(
						fit: BoxFit.scaleDown,
						child: Text(
							formatCents(balance),
							style: TextStyle(
								color: scheme.onPrimary,
								fontSize: 38,
								fontWeight: FontWeight.w800,
							),
						),
					),
					const SizedBox(height: 16),
					Container(
						padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
						decoration: BoxDecoration(
							color: Colors.white.withValues(alpha: 0.18),
							borderRadius: BorderRadius.circular(20),
						),
						child: Row(
							mainAxisSize: MainAxisSize.min,
							children: [
								Icon(
									positive ? Icons.trending_up : Icons.trending_down,
									size: 18,
									color: scheme.onPrimary,
								),
								const SizedBox(width: 6),
								Text(
									'Resultado do mês: ${formatCents(monthResult)}',
									style: TextStyle(color: scheme.onPrimary, fontWeight: FontWeight.w600),
								),
							],
						),
					),
				],
			),
		);
	}
}

class _StatCard extends StatelessWidget {
	const _StatCard({
		required this.label,
		required this.cents,
		required this.color,
		required this.icon,
	});

	final String label;
	final int cents;
	final Color color;
	final IconData icon;

	@override
	Widget build(BuildContext context) {
		return Card(
			child: Padding(
				padding: const EdgeInsets.all(14),
				child: Row(
					children: [
						CircleAvatar(
							backgroundColor: color.withValues(alpha: 0.14),
							child: Icon(icon, color: color),
						),
						const SizedBox(width: 12),
						Expanded(
							child: Column(
								crossAxisAlignment: CrossAxisAlignment.start,
								children: [
									Text(label, style: Theme.of(context).textTheme.bodySmall),
									FittedBox(
										fit: BoxFit.scaleDown,
										alignment: Alignment.centerLeft,
										child: Text(
											formatCents(cents),
											style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color),
										),
									),
								],
							),
						),
					],
				),
			),
		);
	}
}

class _AlertBanner extends StatelessWidget {
	const _AlertBanner({required this.overdue, required this.dueSoon});

	final int overdue;
	final int dueSoon;

	@override
	Widget build(BuildContext context) {
		return Card(
			color: expenseColor.withValues(alpha: 0.10),
			child: Padding(
				padding: const EdgeInsets.all(16),
				child: Row(
					children: [
						const Icon(Icons.notifications_active_outlined, color: expenseColor),
						const SizedBox(width: 12),
						Expanded(
							child: Column(
								crossAxisAlignment: CrossAxisAlignment.start,
								children: [
									if (overdue > 0)
										Text(
											'${formatCents(overdue)} em atraso',
											style: const TextStyle(fontWeight: FontWeight.w700, color: expenseColor),
										),
									if (dueSoon > 0) Text('${formatCents(dueSoon)} vencem nos próximos 7 dias'),
								],
							),
						),
					],
				),
			),
		);
	}
}

class _CategoryBars extends StatelessWidget {
	const _CategoryBars({required this.items});

	final List<CategoryTotal> items;

	@override
	Widget build(BuildContext context) {
		if (items.isEmpty) {
			return const Card(
				child: Padding(
					padding: EdgeInsets.all(20),
					child: Text('Nenhuma despesa paga neste mês.'),
				),
			);
		}
		final scheme = Theme.of(context).colorScheme;
		final palette = [
			scheme.primary,
			scheme.tertiary,
			scheme.secondary,
			Colors.teal,
			Colors.orange,
			Colors.pink,
		];
		final total = items.fold<int>(0, (sum, i) => sum + i.cents);
		final shown = items.take(6).toList();

		return Card(
			child: Padding(
				padding: const EdgeInsets.all(16),
				child: Column(
					children: [
						for (var i = 0; i < shown.length; i++)
							Padding(
								padding: const EdgeInsets.symmetric(vertical: 6),
								child: Column(
									crossAxisAlignment: CrossAxisAlignment.start,
									children: [
										Row(
											children: [
												Expanded(child: Text(shown[i].name)),
												Text(
													formatCents(shown[i].cents),
													style: const TextStyle(fontWeight: FontWeight.w700),
												),
												SizedBox(
													width: 48,
													child: Text(
														'${(shown[i].cents * 100 / total).round()}%',
														textAlign: TextAlign.right,
														style: Theme.of(context).textTheme.bodySmall,
													),
												),
											],
										),
										const SizedBox(height: 6),
										ClipRRect(
											borderRadius: BorderRadius.circular(8),
											child: LinearProgressIndicator(
												value: shown[i].cents / total,
												minHeight: 8,
												backgroundColor: scheme.surfaceContainerHighest,
												color: palette[i % palette.length],
											),
										),
									],
								),
							),
					],
				),
			),
		);
	}
}

class _AccountList extends StatelessWidget {
	const _AccountList({required this.accounts, required this.balances});

	final List<FinancialAccount> accounts;
	final Map<int, int> balances;

	IconData _iconFor(AccountType t) => switch (t) {
		AccountType.bank => Icons.account_balance,
		AccountType.digital => Icons.smartphone,
		AccountType.cash => Icons.payments_outlined,
		AccountType.wallet => Icons.account_balance_wallet_outlined,
	};

	@override
	Widget build(BuildContext context) {
		if (accounts.isEmpty) {
			return const Card(
				child: Padding(
					padding: EdgeInsets.all(20),
					child: Text('Nenhuma conta cadastrada. Comece pela aba Contas.'),
				),
			);
		}
		return Card(
			child: Column(
				children: [
					for (var i = 0; i < accounts.length; i++) ...[
						ListTile(
							leading: CircleAvatar(child: Icon(_iconFor(accounts[i].type))),
							title: Text(
								accounts[i].name,
								style: const TextStyle(fontWeight: FontWeight.w600),
							),
							trailing: Text(
								formatCents(balances[accounts[i].id] ?? 0),
								style: TextStyle(
									fontWeight: FontWeight.w700,
									color: (balances[accounts[i].id] ?? 0) >= 0 ? incomeColor : expenseColor,
								),
							),
						),
						if (i < accounts.length - 1) const Divider(height: 1, indent: 72),
					],
				],
			),
		);
	}
}