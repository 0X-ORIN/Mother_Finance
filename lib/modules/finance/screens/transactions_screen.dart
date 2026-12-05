import 'dart:io' show File;

import 'package:file_picker/file_picker.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../repositories/attachments_repository.dart';
import 'attachments_section.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables.dart';
import '../../../shared/utilities/colors.dart';
import '../../../shared/utilities/dates.dart';
import '../../../shared/utilities/money.dart';
import '../../../shared/utilities/month.dart';
import '../../../shared/utilities/scope_filter.dart';
import '../../../shared/widgets/account_picker.dart';
import '../../../shared/widgets/confirm_dialog.dart';
import '../../../shared/widgets/month_selector.dart';
import '../../../shared/widgets/scope_selector.dart';
import '../../accounts/accounts_repository.dart';
import '../../categories/categories_repository.dart';
import '../../categories/categories_screen.dart';
import '../repositories/transactions_repository.dart';
import '../services/balance_service.dart';
import '../../../shared/widgets/empty_state.dart';

enum _Filter { all, pending, overdue, settled }

enum _Repeat { none, monthly, installments }

class TransactionsScreen extends StatefulWidget {
	const TransactionsScreen({
		super.key,
		required this.repository,
		required this.accountsRepository,
		required this.categoriesRepository,
    required this.attachmentsRepository,
	});

	final TransactionsRepository repository;
	final AccountsRepository accountsRepository;
	final CategoriesRepository categoriesRepository;
  final AttachmentsRepository attachmentsRepository;

	@override
	State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
	_Filter _filter = _Filter.all;

	TransactionsRepository get repository => widget.repository;
	AccountsRepository get accountsRepository => widget.accountsRepository;
	CategoriesRepository get categoriesRepository => widget.categoriesRepository;
  AttachmentsRepository get attachmentsRepository => widget.attachmentsRepository;

	List<Category> _categories = [];
	StreamSubscription<List<Category>>? _categorySub;

	@override
	void initState() {
		super.initState();
		_categorySub = categoriesRepository.watchAll().listen((list) {
			setState(() => _categories = list);
		});
	}

	@override
	void dispose() {
		_categorySub?.cancel();
		super.dispose();
	}

	String _filterLabel(_Filter f) => switch (f) {
		_Filter.all => 'Todas',
		_Filter.pending => 'Pendentes',
		_Filter.overdue => 'Em atraso',
		_Filter.settled => 'Realizadas',
	};

	String _titleOf(FinancialTransaction t) {
		final n = t.installmentNumber;
		final total = t.installmentCount;
		return (n == null || total == null) ? t.description : '${t.description} ($n/$total)';
	}

	bool _isOverdue(FinancialTransaction t) =>
		t.status == 'pending' && t.dueDate != null && daysUntil(t.dueDate!) < 0;

	String _statusLabel(FinancialTransaction t) {
		if (t.status == 'canceled') return 'cancelado';
		if (t.status == 'settled') {
			return t.type == TransactionType.income ? 'recebido' : 'pago';
		}
		final due = t.dueDate;
		if (due == null) return 'pendente';
		final days = daysUntil(due);
		if (days < 0) return 'vencido há ${-days} dia${days == -1 ? '' : 's'}';
		if (days == 0) return 'vence hoje';
		if (days == 1) return 'vence amanhã';
		return 'vence em $days dias (${formatDate(due)})';
	}

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(
				title: const Text('Lançamentos'),
				actions: [
					IconButton(
						tooltip: 'Nova transferência',
						icon: const Icon(Icons.swap_horiz),
						onPressed: () => _showTransferForm(context),
					),
					IconButton(
						tooltip: 'Nomes prontos (categorias)',
						icon: const Icon(Icons.label_outline),
						onPressed: () => Navigator.push(
							context,
							MaterialPageRoute(
								builder: (_) => CategoriesScreen(repository: categoriesRepository),
							),
						),
					),
				],
			),
			body: ListenableBuilder(
				listenable: Listenable.merge([selectedMonth, selectedScope]),
				builder: (context, _) {
					final month = selectedMonth.value;
					return Column(
						children: [
							MonthSelector(month: month, onChanged: (m) => selectedMonth.value = m),
							const ScopeSelector(),
							Align(
								alignment: Alignment.centerLeft,
								child: Padding(
									padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
									child: Wrap(
										spacing: 8,
										children: [
											for (final f in _Filter.values)
												ChoiceChip(
													label: Text(_filterLabel(f)),
													selected: _filter == f,
													onSelected: (_) => setState(() => _filter = f),
												),
										],
									),
								),
							),
							Expanded(child: _buildList(month, selectedScope.value)),
						],
					);
				},
			),
			floatingActionButton: FloatingActionButton(
				onPressed: () => _showFormDialog(context),
				child: const Icon(Icons.add),
			),
		);
	}

	Widget _buildList(DateTime month, Scope? scope) {
		return StreamBuilder<List<FinancialAccount>>(
			stream: accountsRepository.watchAll(),
			builder: (context, accountsSnapshot) {
				final names = {
					for (final a in accountsSnapshot.data ?? <FinancialAccount>[]) a.id: a.name,
				};
				return StreamBuilder<List<FinancialTransaction>>(
					stream: repository.watchAll(),
					builder: (context, snapshot) {
						final visible = (snapshot.data ?? <FinancialTransaction>[]).where((t) {
							if (t.transferGroupId == null && scope != null && t.scope != scope) return false;
							if (_filter == _Filter.overdue) return _isOverdue(t);
							if (!isSameMonth(referenceDate(t), month)) return false;
							return switch (_filter) {
								_Filter.all => true,
								_Filter.pending => t.status == 'pending',
								_Filter.overdue => false,
								_Filter.settled => t.status == 'settled',
							};
						}).toList();

						if (_filter == _Filter.pending || _filter == _Filter.overdue) {
							visible.sort((a, b) {
								final ad = a.dueDate;
								final bd = b.dueDate;
								if (ad == null && bd == null) return 0;
								if (ad == null) return 1;
								if (bd == null) return -1;
								return ad.compareTo(bd);
							});
						}

						if (visible.isEmpty) {
							return const EmptyState(
								icon: Icons.receipt_long_outlined,
								message: 'Nenhum lançamento neste período.\nToque no + para adicionar.',
							);
						}

						return ListView.separated(
							padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
							separatorBuilder: (_, _) => const SizedBox(height: 8),
							itemCount: visible.length,
							itemBuilder: (context, i) {
								final t = visible[i];
								final canceled = t.status == 'canceled';
								final isIncome = t.type == TransactionType.income;
								final isTransfer = t.transferGroupId != null;
								final isMonthly = t.seriesId != null && t.installmentCount == null;
								final sign = isTransfer ? '⇄' : (isIncome ? '+' : '-');
								final color = canceled
									? Colors.grey
									: (isTransfer
										? Colors.blueGrey
										: (isIncome ? incomeColor : expenseColor));
								return ListTile(
                  tileColor: Theme.of(context).cardTheme.color,
									leading: CircleAvatar(
										backgroundColor: color.withValues(alpha: 0.14),
										child: Icon(
											isTransfer
												? Icons.swap_horiz
												: (isIncome ? Icons.arrow_downward : Icons.arrow_upward),
											color: color,
										),
									),
									onTap: () => isTransfer
										? _showTransferDialog(context, t)
										: _showFormDialog(context, existing: t),
									title: Text(
										_titleOf(t),
										style: TextStyle(
											color: canceled ? Colors.grey : null,
											decoration: canceled ? TextDecoration.lineThrough : null,
										),
									),
									subtitle: Text(
										'${names[t.accountId] ?? 'Sem conta'} · ${_statusLabel(t)}${isMonthly ? ' · todo mês' : ''}',
										style: TextStyle(color: _isOverdue(t) ? expenseColor : null),
									),
									trailing: Row(
										mainAxisSize: MainAxisSize.min,
										children: [
											Text(
												'$sign ${formatCents(t.amount)}',
												style: TextStyle(
													fontWeight: FontWeight.bold,
													color: color,
													decoration: canceled ? TextDecoration.lineThrough : null,
												),
											),
											if (t.status == 'pending')
												IconButton(
													tooltip: isIncome ? 'Marcar como recebido' : 'Marcar como pago',
													icon: const Icon(Icons.check_circle_outline),
													onPressed: () => _showSettleDialog(context, t),
												),
										],
									),
								);
							},
						);
					},
				);
			},
		);
	}

	Future<void> _showTransferForm(BuildContext context) async {
		final amountController = TextEditingController();
		FinancialAccount? from;
		FinancialAccount? to;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) {
					final canSave = from != null && to != null && from!.id != to!.id;
					return AlertDialog(
						title: const Text('Nova transferência'),
						content: SizedBox(
							width: 400,
							child: StreamBuilder<List<FinancialAccount>>(
								stream: accountsRepository.watchAll(),
								builder: (context, snapshot) {
									final accounts = (snapshot.data ?? <FinancialAccount>[])
										.where((a) => a.isActive)
										.toList();
									return Column(
										mainAxisSize: MainAxisSize.min,
										crossAxisAlignment: CrossAxisAlignment.start,
										children: [
											const Text('De'),
											AccountPicker(
												accounts: accounts,
												selectedId: from?.id,
												placeholder: 'Conta de origem',
												onSelected: (a) => setState(() => from = a),
												onToggleFavorite: accountsRepository.toggleFavorite,
											),
											const SizedBox(height: 12),
											const Text('Para'),
											AccountPicker(
												accounts: accounts,
												selectedId: to?.id,
												placeholder: 'Conta de destino',
												onSelected: (a) => setState(() => to = a),
												onToggleFavorite: accountsRepository.toggleFavorite,
											),
											TextField(
												controller: amountController,
												decoration: const InputDecoration(labelText: 'Valor (ex: 20,00)'),
											),
										],
									);
								},
							),
						),
						actions: [
							TextButton(
								onPressed: () => Navigator.pop(context),
								child: const Text('Voltar'),
							),
							FilledButton(
								onPressed: !canSave
									? null
									: () async {
										final cents = parseCents(amountController.text);
										if (cents == null || cents <= 0) return;
										await repository.createTransfer(
											fromAccountId: from!.id,
											toAccountId: to!.id,
											fromName: from!.name,
											toName: to!.name,
											amount: cents,
										);
										if (context.mounted) Navigator.pop(context);
									},
								child: const Text('Transferir'),
							),
						],
					);
				},
			),
		);
	}

	Future<void> _showTransferDialog(BuildContext context, FinancialTransaction t) async {
		final isCanceled = t.status == 'canceled';
		await showDialog<void>(
			context: context,
			builder: (context) => AlertDialog(
				title: const Text('Transferência'),
				content: Text(
					'${t.description}\n${formatCents(t.amount)}\n\nAs duas pontas da transferência são alteradas juntas.',
				),
				actions: [
					TextButton(
						onPressed: () async {
							final ok = await confirmDialog(
								context,
								title: 'Excluir definitivamente?',
								message:
									'A transferência (as duas pontas) será apagada de vez e os saldos serão recalculados. Não dá para desfazer.',
							);
							if (!ok || !context.mounted) return;
							await repository.delete(t.id);
							if (context.mounted) Navigator.pop(context);
						},
						child: const Text('Excluir'),
					),
					if (!isCanceled)
						TextButton(
							onPressed: () async {
								await repository.cancel(t.id);
								if (context.mounted) Navigator.pop(context);
							},
							child: const Text('Cancelar transferência'),
						),
					TextButton(
						onPressed: () => Navigator.pop(context),
						child: const Text('Fechar'),
					),
				],
			),
		);
	}

	Future<void> _showSettleDialog(BuildContext context, FinancialTransaction t) async {
		final isIncome = t.type == TransactionType.income;
		int? accountId = t.accountId;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(isIncome ? 'Receber em qual conta?' : 'Pagar com qual conta?'),
					content: SizedBox(
						width: 400,
						child: Column(
							mainAxisSize: MainAxisSize.min,
							crossAxisAlignment: CrossAxisAlignment.start,
							children: [
								Text('${t.description} · ${formatCents(t.amount)}'),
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
							],
						),
					),
					actions: [
						TextButton(
							onPressed: () => Navigator.pop(context),
							child: const Text('Voltar'),
						),
						FilledButton(
							onPressed: accountId == null
								? null
								: () async {
									await repository.settle(t.id, accountId: accountId!);
									if (context.mounted) Navigator.pop(context);
								},
							child: Text(isIncome ? 'Confirmar recebimento' : 'Confirmar pagamento'),
						),
					],
				),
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
		DateTime? dueDate = existing?.dueDate;
		final isCanceled = existing?.status == 'canceled';
		var repeat = _Repeat.none;
		final timesController = TextEditingController(text: '10');
    final pendingFiles = <PlatformFile>[];

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(existing == null ? 'Novo lançamento' : 'Editar lançamento'),
					content: SizedBox(
						width: 400,
						child: SingleChildScrollView(
							child: Column(
								mainAxisSize: MainAxisSize.min,
								children: [
									DropdownMenu<String>(
										key: ValueKey('nome-$type-$scope'),
										controller: descController,
										label: const Text('Nome (escolha ou digite)'),
										expandedInsets: EdgeInsets.zero,
										enableFilter: true,
										requestFocusOnTap: true,
										menuHeight: 220,
										dropdownMenuEntries: [
											for (final c in _categories)
												if (c.type == type && (c.scope == null || c.scope == scope))
													DropdownMenuEntry(value: c.name, label: c.name),
										],
									),
									TextField(
										controller: amountController,
										decoration: const InputDecoration(labelText: 'Valor (ex: 49,90)'),
									),
									const SizedBox(height: 12),
									SegmentedButton<TransactionType>(
										segments: const [
											ButtonSegment(value: TransactionType.expense, label: Text('Despesa')),
											ButtonSegment(value: TransactionType.income, label: Text('Receita')),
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
									if (repeat == _Repeat.none) ...[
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
										Align(
											alignment: Alignment.centerLeft,
											child: Padding(
												padding: const EdgeInsets.only(top: 4),
												child: Text(
													settled
														? 'Em qual conta o dinheiro entrou ou saiu?'
														: 'A conta é escolhida na hora de pagar ou receber.',
													style: Theme.of(context).textTheme.bodySmall,
												),
											),
										),
									],
									ListTile(
										contentPadding: EdgeInsets.zero,
										title: Text(
											dueDate == null
												? 'Sem vencimento'
												: '${repeat == _Repeat.none ? 'Vence em' : 'Primeiro vencimento:'} ${formatDate(dueDate!)}',
										),
										trailing: Row(
											mainAxisSize: MainAxisSize.min,
											children: [
												if (dueDate != null && repeat == _Repeat.none)
													IconButton(
														tooltip: 'Remover vencimento',
														icon: const Icon(Icons.clear),
														onPressed: () => setState(() => dueDate = null),
													),
												IconButton(
													tooltip: 'Escolher vencimento',
													icon: const Icon(Icons.event),
													onPressed: () async {
														final picked = await showDatePicker(
															context: context,
															initialDate: dueDate ?? DateTime.now(),
															firstDate: DateTime(2020),
															lastDate: DateTime(2100),
														);
														if (picked != null) setState(() => dueDate = picked);
													},
												),
											],
										),
									),
									if (existing == null)
										Padding(
											padding: const EdgeInsets.only(top: 12),
											child: SegmentedButton<_Repeat>(
												segments: const [
													ButtonSegment(value: _Repeat.none, label: Text('Única')),
													ButtonSegment(value: _Repeat.monthly, label: Text('Todo mês')),
													ButtonSegment(value: _Repeat.installments, label: Text('Parcelada')),
												],
												selected: {repeat},
												onSelectionChanged: (s) => setState(() {
													repeat = s.first;
													if (repeat != _Repeat.none) {
														settled = false;
														accountId = null;
														dueDate ??= DateTime.now();
														timesController.text = '10';
													}
												}),
											),
										),
									if (repeat == _Repeat.monthly)
										Padding(
											padding: const EdgeInsets.only(top: 8),
											child: Text(
												'Repete todo mês, no mesmo dia do vencimento, até você encerrar. A conta é escolhida na hora de pagar.',
												style: Theme.of(context).textTheme.bodySmall,
											),
										)
									else if (repeat == _Repeat.installments)
										TextField(
											controller: timesController,
											decoration: const InputDecoration(
												labelText: 'Quantas parcelas? (o valor acima é o de cada uma)',
											),
										)
									else
										SwitchListTile(
											contentPadding: EdgeInsets.zero,
											title: Text(type == TransactionType.income ? 'Já recebido' : 'Já pago'),
											value: settled,
											onChanged: (v) => setState(() => settled = v),
										),
                  if (repeat == _Repeat.none) ...[
										const SizedBox(height: 8),
										AttachmentsSection(
											repository: attachmentsRepository,
											transactionId: existing?.id,
											pending: pendingFiles,
											onPendingChanged: () => setState(() {}),
										),
									],
								],
							),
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
											'O lançamento "${existing.description}" será apagado de vez e os saldos serão recalculados. Não dá para desfazer.',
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
								child: const Text('Cancelar lançamento'),
							),
						if (existing != null && existing.seriesId != null && existing.status == 'pending')
							TextButton(
								onPressed: () async {
									final ok = await confirmDialog(
										context,
										title: 'Excluir esta e as próximas?',
										message:
											'Este lançamento e os seguintes que estão em aberto serão apagados, e a repetição é encerrada. Os já pagos ou recebidos ficam. Não dá para desfazer.',
									);
									if (!ok || !context.mounted) return;
									await repository.deleteSeriesFrom(existing);
									if (context.mounted) Navigator.pop(context);
								},
								child: const Text('Excluir esta e as próximas'),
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
									if (description.isEmpty || cents == null || cents <= 0) return;
									if (settled && accountId == null) return;

									final isRepeat = existing == null && repeat != _Repeat.none;
									final times = int.tryParse(timesController.text.trim());
									if (isRepeat &&
											repeat == _Repeat.installments &&
											(times == null || times < 2 || times > 120)) {
										return;
									}

									final categoryId = _categories
										.where(
											(c) =>
												c.type == type &&
												(c.scope == null || c.scope == scope) &&
												c.name.toLowerCase() == description.toLowerCase(),
										)
										.firstOrNull
										?.id;

									if (isRepeat && repeat == _Repeat.monthly) {
										await repository.createRecurring(
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											firstDueDate: dueDate ?? DateTime.now(),
										);
									} else if (isRepeat) {
										await repository.createSeries(
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											accountId: null,
											categoryId: categoryId,
											firstDueDate: dueDate ?? DateTime.now(),
											count: times!,
										);
                  } else if (existing == null) {
										final newId = await repository.create(
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											accountId: accountId,
											categoryId: categoryId,
											settled: settled,
											dueDate: dueDate,
										);
										for (final f in pendingFiles) {
											final path = f.path;
											if (path != null) {
												await attachmentsRepository.add(newId, File(path), f.name);
											}
										}
									} else {
										await repository.update(
											existing.id,
											description: description,
											amount: cents,
											type: type,
											scope: scope,
											accountId: accountId,
											categoryId: categoryId,
											dueDate: dueDate,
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