import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';
import '../../shared/utilities/colors.dart';
import '../../shared/widgets/confirm_dialog.dart';
import 'categories_repository.dart';

class CategoriesScreen extends StatelessWidget {
	const CategoriesScreen({super.key, required this.repository});

	final CategoriesRepository repository;

	String _scopeLabel(Scope? s) => switch (s) {
		null => 'Pessoal e comercial',
		Scope.personal => 'Pessoal',
		Scope.business => 'Comercial',
	};

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(title: const Text('Categorias')),
			body: StreamBuilder<List<Category>>(
				stream: repository.watchAll(),
				builder: (context, snapshot) {
					final items = snapshot.data ?? <Category>[];
					if (items.isEmpty) {
						return const Center(child: Text('Nenhuma categoria'));
					}
					return ListView(
						children: [
							for (final c in items)
								ListTile(
									leading: Icon(
										c.type == TransactionType.income
											? Icons.arrow_downward
											: Icons.arrow_upward,
										color: c.type == TransactionType.income ? incomeColor : expenseColor,
									),
									title: Text(c.name),
									subtitle: Text(
										'${c.type == TransactionType.income ? 'Receita' : 'Despesa'} · ${_scopeLabel(c.scope)}',
									),
									trailing: PopupMenuButton<String>(
										onSelected: (value) async {
											if (value == 'edit') {
												_showFormDialog(context, existing: c);
											} else {
												final ok = await confirmDialog(
													context,
													title: 'Excluir categoria?',
													message:
														'Os lançamentos de "${c.name}" ficam sem categoria. Eles não são apagados.',
												);
												if (ok) await repository.delete(c);
											}
										},
										itemBuilder: (context) => const [
											PopupMenuItem(value: 'edit', child: Text('Editar categoria')),
											PopupMenuItem(value: 'delete', child: Text('Excluir categoria')),
										],
									),
								),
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

	Future<void> _showFormDialog(BuildContext context, {Category? existing}) async {
		final nameController = TextEditingController(text: existing?.name ?? '');
		var type = existing?.type ?? TransactionType.expense;
		Scope? scope = existing?.scope;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: Text(existing == null ? 'Nova categoria' : 'Editar categoria'),
					content: SizedBox(
						width: 400,
						child: Column(
							mainAxisSize: MainAxisSize.min,
							children: [
								TextField(
									controller: nameController,
									decoration: const InputDecoration(labelText: 'Nome'),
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
								SegmentedButton<Scope?>(
									segments: const [
										ButtonSegment(value: null, label: Text('Ambos')),
										ButtonSegment(value: Scope.personal, label: Text('Pessoal')),
										ButtonSegment(value: Scope.business, label: Text('Comercial')),
									],
									selected: {scope},
									onSelectionChanged: (s) => setState(() => scope = s.first),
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
								final name = nameController.text.trim();
								if (name.isEmpty) return;
								if (existing == null) {
									await repository.create(name: name, type: type, scope: scope);
								} else {
									await repository.update(existing, name: name, type: type, scope: scope);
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