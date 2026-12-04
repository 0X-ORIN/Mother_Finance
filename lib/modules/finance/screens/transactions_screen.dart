import 'package:material_ui/material_ui.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../shared/utilities/colors.dart';
import '../../../shared/utilities/money.dart';
import '../../../shared/widgets/account_picker.dart';
import '../../accounts/accounts_repository.dart';
import '../repositories/transactions_repository.dart';
import '../../../shared/widgets/confirm_dialog.dart';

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
									final canceled = t.status == 'canceled';
									final sign = t.type == TransactionType.income ? '+' : '-';
									final status = switch (t.status) {
										'settled' => 'realizada',
										'canceled' => 'cancelada',
										_ => 'pendente',
									};
									final color = canceled
										? Colors.grey
										: (t.type == TransactionType.income ? incomeColor : expenseColor);
									return ListTile(
										onTap: () => _showFormDialog(context, existing: t),
										title: Text(
											t.description,
											style: TextStyle(
												color: canceled ? Colors.grey : null,
												decoration: canceled ? TextDecoration.lineThrough : null,
											),
										),
										subtitle: Text('${names[t.accountId] ?? '?'} · $status'),
										trailing: Text(
											'$sign ${formatCents(t.amount)}',
											style: TextStyle(
												fontWeight: FontWeight.bold,
												color: color,
												decoration: canceled ? TextDecoration.lineThrough : null,
											),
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

	Future<void> _showFormDialog(
		BuildContext context, {
		FinancialTransaction? existing,
	}) async {
		final descController = TextEditingController(text: existing?.description ?? '');
		final amountController = TextEditingController(
			text: existing == null ? '' : formatCents(existing.amount).replaceAll('R\$ ', ''),
		);
		var type = existing?.type ?? TransactionType.expense;
		var scope = existing?.scope ?? Scope.personal;
		var settled = existing == null ? true : existing.status == 'settled';
		int? accountId = existing?.accountId;
    final isCanceled = existing?.status == 'canceled';

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(existing == null ? 'Nova movimentação' : 'Editar movimentação'),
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
										accounts: (snapshot.data ?? <FinancialAccount>[])
											.where((a) => a.isActive)
											.toList(),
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
						if (existing != null)
							TextButton(
								onPressed: () async {
									final ok = await confirmDialog(
										context,
										title: 'Excluir definitivamente?',
										message:
											'A movimentação "${existing.description}" será apagada de vez e os saldos serão recalculados. Não dá para desfazer.',
									);
									if (!ok || !context.mounted) return;
									await repository.delete(existing.id);
									if (context.mounted) Navigator.pop(context);
								},
								child: const Text('Excluir'),
							),
						if (existing != null && !isCanceled)
							TextButton(
								onPressed: () async {
									await repository.cancel(existing.id);
									if (context.mounted) Navigator.pop(context);
								},
								child: const Text('Cancelar movimentação'),
							),
						TextButton(
							onPressed: () => Navigator.pop(context),
							child: const Text('Fechar'),
						),
						if (!isCanceled)
							FilledButton(
								onPressed: () async {
									final description = descController.text.trim();
									final cents = parseCents(amountController.text);
									if (description.isEmpty || cents == null || cents <= 0 || accountId == null) {
										return;
									}
									if (existing == null) {
										await repository.create(
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											accountId: accountId!,
											settled: settled,
										);
									} else {
										await repository.update(
											existing.id,
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											accountId: accountId!,
											settledAt: settled ? (existing.settledAt ?? DateTime.now()) : null,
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