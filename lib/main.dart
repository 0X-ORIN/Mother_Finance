import 'package:material_ui/material_ui.dart';

import 'core/database/app_database.dart';
import 'core/security/auth_controller.dart';
import 'core/security/auth_repository.dart';
import 'core/security/password_hasher.dart';
import 'core/storage/attachment_storage.dart';
import 'modules/accounts/accounts_repository.dart';
import 'modules/accounts/accounts_screen.dart';
import 'modules/auth/auth_gate.dart';
import 'modules/categories/categories_repository.dart';
import 'modules/finance/repositories/attachments_repository.dart';
import 'modules/finance/repositories/transactions_repository.dart';
import 'modules/finance/screens/dashboard_screen.dart';
import 'modules/finance/screens/transactions_screen.dart';
import 'core/backup/backup_service.dart';
import 'shared/theme/app_theme.dart';

final database = AppDatabase();
final accountsRepository = AccountsRepository(database);
final transactionsRepository = TransactionsRepository(database);
final categoriesRepository = CategoriesRepository(database);
final attachmentStorage = AttachmentStorage();
final attachmentsRepository = AttachmentsRepository(database, attachmentStorage);
final authController = AuthController(AuthRepository(database, PasswordHasher()));
final backupService = BackupService(database, attachmentStorage);

Future<void> main() async {
	WidgetsFlutterBinding.ensureInitialized();
	await transactionsRepository.generateRecurring();
	await attachmentsRepository.cleanupOrphans();
	await authController.init();
	runApp(const MyApp());
}

class MyApp extends StatelessWidget {
	const MyApp({super.key});

	@override
	Widget build(BuildContext context) {
		return MaterialApp(
			title: 'Mother Finance',
			debugShowCheckedModeBanner: false,
			navigatorKey: rootNavigatorKey,
			theme: buildTheme(Brightness.light),
			darkTheme: buildTheme(Brightness.dark),
			themeMode: ThemeMode.system,
			locale: const Locale('pt', 'BR'),
			supportedLocales: const [Locale('pt', 'BR')],
			localizationsDelegates: GlobalMaterialLocalizations.delegates,
			home: AuthGate(controller: authController, child: const HomeShell()),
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
						categoriesRepository: categoriesRepository,
						backupService: backupService,
						onLock: authController.lock,
					),
					AccountsScreen(
						repository: accountsRepository,
						transactionsRepository: transactionsRepository,
					),
					TransactionsScreen(
						repository: transactionsRepository,
						accountsRepository: accountsRepository,
						categoriesRepository: categoriesRepository,
						attachmentsRepository: attachmentsRepository,
					),
				],
			),
			bottomNavigationBar: NavigationBar(
				selectedIndex: _index,
				onDestinationSelected: (i) => setState(() => _index = i),
				destinations: const [
					NavigationDestination(
						icon: Icon(Icons.dashboard_outlined),
						selectedIcon: Icon(Icons.dashboard),
						label: 'Painel',
					),
					NavigationDestination(
						icon: Icon(Icons.account_balance_wallet_outlined),
						selectedIcon: Icon(Icons.account_balance_wallet),
						label: 'Contas',
					),
					NavigationDestination(
						icon: Icon(Icons.receipt_long_outlined),
						selectedIcon: Icon(Icons.receipt_long),
						label: 'Lançamentos',
					),
				],
			),
		);
	}
}