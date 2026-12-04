import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/database/tables.dart';
import '../../shared/utilities/money.dart';
import 'accounts_repository.dart';
import 'bank_catalog.dart';

class AccountsScreen extends StatelessWidget {
	const AccountsScreen({super.key, required this.repository});

	final AccountsRepository repository;

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			appBar: AppBar(title: const Text('Contas')),
			body: StreamBuilder<List<FinancialAccount>>(
				stream: repository.watchAll(),
				builder: (context, snapshot) {
					final accounts = snapshot.data ?? [];
					if (accounts.isEmpty) {
						return const Center(child: Text('Nenhuma conta cadastrada'));
					}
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
								trailing: Text(formatCents(a.initialBalance)),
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
		final nameController = TextEditingController();
		final balanceController = TextEditingController();
		var type = AccountType.bank;

		await showDialog<void>(
			context: context,
			builder: (context) => StatefulBuilder(
				builder: (context, setState) => AlertDialog(
					title: const Text('Nova conta'),
					content: Column(
						mainAxisSize: MainAxisSize.min,
						children: [
              DropdownMenu<String>(
								controller: nameController,
                menuHeight: 220,
								label: const Text('Nome (escolha ou digite)'),
								expandedInsets: EdgeInsets.zero,
								enableFilter: true,
								requestFocusOnTap: true,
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
								await repository.create(
									name: name,
									type: type,
									initialBalance: cents,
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