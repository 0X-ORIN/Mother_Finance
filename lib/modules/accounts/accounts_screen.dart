import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';
import '../../shared/utilities/money.dart';
import 'accounts_repository.dart';
import 'bank_catalog.dart';
import '../finance/repositories/transactions_repository.dart';
import '../finance/services/balance_service.dart';
import '../../shared/widgets/confirm_dialog.dart';

class AccountsScreen extends StatelessWidget {
		const AccountsScreen({
		super.key,
		required this.repository,
		required this.transactionsRepository,
	});

	final AccountsRepository repository;
	final TransactionsRepository transactionsRepository;

		@override
	Widget build(BuildContext context) {
		return Scaffold(
				appBar: AppBar(
				title: const Text('Contas'),
				actions: [
					IconButton(
						icon: const Icon(Icons.inventory_2_outlined),
						tooltip: 'Contas arquivadas',
						onPressed: () => _showArchivedDialog(context),
					),
				],
			),
			body: StreamBuilder<List<FinancialAccount>>(
				stream: repository.watchAll(),
				builder: (context, snapshot) {
					final accounts = (snapshot.data ?? <FinancialAccount>[])
						.where((a) => a.isActive)
						.toList();
					if (accounts.isEmpty) {
						return const Center(child: Text('Nenhuma conta cadastrada'));
					}
					return StreamBuilder<List<FinancialTransaction>>(
						stream: transactionsRepository.watchAll(),
						builder: (context, txSnapshot) {
							final summary = calculateSummary(accounts, txSnapshot.data ?? []);
							return ListView.builder(
								itemCount: accounts.length,
								itemBuilder: (context, i) {
									final a = accounts[i];
									return ListTile(
										leading: IconButton(
											icon: Icon(a.isFavorite ? Icons.star : Icons.star_border),
											onPressed: () => repository.toggleFavorite(a),
										),
										title: Text(a.name),
										subtitle: Text(a.type.name),
										trailing: Row(
											mainAxisSize: MainAxisSize.min,
											children: [
												Text(formatCents(summary.balanceByAccount[a.id] ?? 0)),
												PopupMenuButton<String>(
													onSelected: (value) {
														if (value == 'edit') _showFormDialog(context, existing: a);
														if (value == 'archive') repository.archive(a);
													},
													itemBuilder: (context) => const [
														PopupMenuItem(value: 'edit', child: Text('Editar conta')),
														PopupMenuItem(value: 'archive', child: Text('Arquivar conta')),
													],
												),
											],
										),
									);
								},
							);
						},
					);
				},
			),
			floatingActionButton: FloatingActionButton(
        onPressed: () => _showFormDialog(context),
				child: const Icon(Icons.add),
			),
		);
	}

  Future<void> _showArchivedDialog(BuildContext context) {
		return showDialog<void>(
			context: context,
			builder: (context) => AlertDialog(
				title: const Text('Contas arquivadas'),
				content: SizedBox(
					width: 400,
					child: StreamBuilder<List<FinancialAccount>>(
						stream: repository.watchAll(),
						builder: (context, snapshot) {
							final archived = (snapshot.data ?? <FinancialAccount>[])
								.where((a) => !a.isActive)
								.toList();
							if (archived.isEmpty) {
								return const Text('Nenhuma conta arquivada.');
							}
							return ListView(
								shrinkWrap: true,
								children: [
									for (final a in archived)
										ListTile(
											title: Text(a.name),
											trailing: TextButton(
												onPressed: () => repository.restore(a),
												child: const Text('Restaurar'),
											),
										),
								],
							);
						},
					),
				),
				actions: [
					TextButton(
						onPressed: () => Navigator.pop(context),
						child: const Text('Fechar'),
					),
				],
			),
		);
	}

	Future<void> _showArchivedDialog(BuildContext context) {
		return showDialog<void>(
			context: context,
			builder: (context) => AlertDialog(
				title: const Text('Contas arquivadas'),
				content: SizedBox(
					width: 480,
					child: StreamBuilder<List<FinancialAccount>>(
						stream: repository.watchAll(),
						builder: (context, snapshot) {
							final archived = (snapshot.data ?? <FinancialAccount>[])
								.where((a) => !a.isActive)
								.toList();
							if (archived.isEmpty) {
								return const Text('Nenhuma conta arquivada.');
							}
							return ListView(
								shrinkWrap: true,
								children: [
									for (final a in archived)
										ListTile(
											title: Text(a.name),
											trailing: Row(
												mainAxisSize: MainAxisSize.min,
												children: [
													TextButton(
														onPressed: () => repository.restore(a),
														child: const Text('Restaurar'),
													),
													TextButton(
														onPressed: () async {
															final count = await transactionsRepository.countByAccount(a.id);
															if (!context.mounted) return;
															final ok = await confirmDialog(
																context,
																title: 'Excluir definitivamente?',
																message:
																	'A conta "${a.name}" e as $count movimentações dela serão apagadas de vez. Não dá para desfazer.',
																confirmLabel: 'Excluir tudo',
															);
															if (ok) await repository.deletePermanently(a);
														},
														child: const Text('Excluir'),
													),
												],
											),
										),
								],
							);
						},
					),
				),
				actions: [
					TextButton(
						onPressed: () => Navigator.pop(context),
						child: const Text('Fechar'),
					),
				],
			),
		);
	}

	Future<void> _showFormDialog(
		BuildContext context, {
		FinancialAccount? existing,
	}) async {
		final nameController = TextEditingController(text: existing?.name ?? '');
		final balanceController = TextEditingController(
			text: existing == null ? '' : formatCents(existing.initialBalance).replaceAll('R\$ ', ''),
		);
		var type = existing?.type ?? AccountType.bank;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(existing == null ? 'Nova conta' : 'Editar conta'),
					content: Column(
						mainAxisSize: MainAxisSize.min,
						children: [
							DropdownMenu<String>(
								controller: nameController,
								label: const Text('Nome (escolha ou digite)'),
								expandedInsets: EdgeInsets.zero,
								enableFilter: true,
								requestFocusOnTap: true,
								menuHeight: 220,
								dropdownMenuEntries: [
									for (final bank in brazilianBanks)
										DropdownMenuEntry(value: bank, label: bank),
								],
							),
							TextField(
								controller: balanceController,
								decoration: const InputDecoration(
									labelText: 'Saldo inicial (ex: 150,00)',
								),
							),
							DropdownButton<AccountType>(
								value: type,
								items: [
									for (final t in AccountType.values)
										DropdownMenuItem(value: t, child: Text(t.name)),
								],
								onChanged: (v) => setState(() => type = v ?? type),
							),
						],
					),
					actions: [
						TextButton(
							onPressed: () => Navigator.pop(context),
							child: const Text('Cancelar'),
						),
						FilledButton(
							onPressed: () async {
								final name = nameController.text.trim();
								final text = balanceController.text.trim();
								final cents = parseCents(text.isEmpty ? '0' : text);
								if (name.isEmpty || cents == null) return;
								if (existing == null) {
									await repository.create(
										name: name,
										type: type,
										initialBalance: cents,
									);
								} else {
									await repository.update(
										existing,
										name: name,
										type: type,
										initialBalance: cents,
									);
								}
								if (context.mounted) Navigator.pop(context);
							},
							child: const Text('Salvar'),
						),
					],
				),
			),
		);
	}
}