import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'modules/accounts/accounts_repository.dart';
import 'modules/accounts/accounts_screen.dart';
import 'modules/finance/repositories/transactions_repository.dart';
import 'modules/finance/screens/transactions_screen.dart';
import 'modules/finance/screens/dashboard_screen.dart';
import 'modules/categories/categories_repository.dart';

final database = AppDatabase();
final accountsRepository = AccountsRepository(database);
final transactionsRepository = TransactionsRepository(database);
final categoriesRepository = CategoriesRepository(database);

void main() {
	runApp(const MyApp());
}

class MyApp extends StatelessWidget {
	const MyApp({super.key});

	@override
	Widget build(BuildContext context) {
		return MaterialApp(
			title: 'Mother Finance',
			theme: ThemeData(
				colorScheme: .fromSeed(seedColor: const Color.fromARGB(255, 77, 25, 112)),
			),
			home: const HomeShell(),
		);
	}
}

class HomeShell extends StatefulWidget {
	const HomeShell({super.key});

	@override
	State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
	int _index = 0;

	@override
	Widget build(BuildContext context) {
		return Scaffold(
			body: IndexedStack(
				index: _index,
								children: [
					DashboardScreen(
						accountsRepository: accountsRepository,
						transactionsRepository: transactionsRepository,
					),
					AccountsScreen(
						repository: accountsRepository,
						transactionsRepository: transactionsRepository,
					),
					TransactionsScreen(
						repository: transactionsRepository,
						accountsRepository: accountsRepository,
            categoriesRepository: categoriesRepository,
					),
				],
			),
			bottomNavigationBar: NavigationBar(
				selectedIndex: _index,
				onDestinationSelected: (i) => setState(() => _index = i),
				destinations: const [
					NavigationDestination(icon: Icon(Icons.dashboard), label: 'Resumo'),
					NavigationDestination(icon: Icon(Icons.account_balance), label: 'Contas'),
					NavigationDestination(icon: Icon(Icons.swap_vert), label: 'Movimentações'),
				],
			),
		);
	}
}