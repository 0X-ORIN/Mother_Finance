import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../shared/utilities/money.dart';
import '../../../shared/widgets/account_picker.dart';
import '../../accounts/accounts_repository.dart';
import '../repositories/transactions_repository.dart';

class TransactionsScreen extends StatelessWidget {
	const TransactionsScreen({
		super.key,
		required this.repository,
		required this.accountsRepository,
	});

	final TransactionsRepository repository;
	final AccountsRepository accountsRepository;

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(title: const Text('Movimentações')),
			body: StreamBuilder<List<FinancialAccount>>(
				stream: accountsRepository.watchAll(),
				builder: (context, accountsSnapshot) {
					final names = {
						for (final a in accountsSnapshot.data ?? <FinancialAccount>[]) a.id: a.name,
					};
					return StreamBuilder<List<FinancialTransaction>>(
						stream: repository.watchAll(),
						builder: (context, snapshot) {
							final items = snapshot.data ?? [];
							if (items.isEmpty) {
								return const Center(child: Text('Nenhuma movimentação'));
							}
							return ListView.builder(
								itemCount: items.length,
								itemBuilder: (context, i) {
									final t = items[i];
									final sign = t.type == TransactionType.income ? '+' : '-';
									final status = t.status == 'settled' ? 'realizada' : 'pendente';
									return ListTile(
										title: Text(t.description),
										subtitle: Text('${names[t.accountId] ?? '?'} · $status'),
										trailing: Text('$sign ${formatCents(t.amount)}'),
									);
								},
							);
						},
					);
				},
			),
			floatingActionButton: FloatingActionButton(
				onPressed: () => _showAddDialog(context),
				child: const Icon(Icons.add),
			),
		);
	}

	Future<void> _showAddDialog(BuildContext context) async {
		final descController = TextEditingController();
		final amountController = TextEditingController();
		var type = TransactionType.expense;
		var scope = Scope.personal;
		var settled = true;
		int? accountId;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: const Text('Nova movimentação'),
					content: SizedBox(
						width: 400,
						child: Column(
							mainAxisSize: MainAxisSize.min,
							children: [
								TextField(
									controller: descController,
									decoration: const InputDecoration(
										labelText: 'Nome (ex: Salário, Mercado)',
									),
								),
								TextField(
									controller: amountController,
									decoration: const InputDecoration(labelText: 'Valor (ex: 49,90)'),
								),
								const SizedBox(height: 12),
								SegmentedButton<TransactionType>(
									segments: const [
										ButtonSegment(value: TransactionType.expense, label: Text('Saída')),
										ButtonSegment(value: TransactionType.income, label: Text('Entrada')),
									],
									selected: {type},
									onSelectionChanged: (s) => setState(() => type = s.first),
								),
								const SizedBox(height: 12),
								SegmentedButton<Scope>(
									segments: const [
										ButtonSegment(value: Scope.personal, label: Text('Pessoal')),
										ButtonSegment(value: Scope.business, label: Text('Comercial')),
									],
									selected: {scope},
									onSelectionChanged: (s) => setState(() => scope = s.first),
								),
								const SizedBox(height: 12),
								StreamBuilder<List<FinancialAccount>>(
									stream: accountsRepository.watchAll(),
									builder: (context, snapshot) => AccountPicker(
										accounts: snapshot.data ?? [],
										selectedId: accountId,
										onSelected: (a) => setState(() => accountId = a.id),
										onToggleFavorite: accountsRepository.toggleFavorite,
									),
								),
								SwitchListTile(
									title: Text(type == TransactionType.income ? 'Já recebido' : 'Já pago'),
									value: settled,
									onChanged: (v) => setState(() => settled = v),
								),
							],
						),
					),
					actions: [
						TextButton(
							onPressed: () => Navigator.pop(context),
							child: const Text('Cancelar'),
						),
						FilledButton(
							onPressed: () async {
								final description = descController.text.trim();
								final cents = parseCents(amountController.text);
								if (description.isEmpty || cents == null || cents <= 0 || accountId == null) {
									return;
								}
								await repository.create(
									description: description,
									amount: cents,
									type: type,
									scope: scope,
									accountId: accountId!,
									settled: settled,
								);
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