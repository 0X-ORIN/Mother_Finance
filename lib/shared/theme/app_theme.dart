import 'package:material_ui/material_ui.dart';

const brandColor = Color(0xFF4D1970);

ThemeData buildTheme(Brightness brightness) {
	final scheme = ColorScheme.fromSeed(seedColor: brandColor, brightness: brightness);
	final isLight = brightness == Brightness.light;
	final surface = isLight ? Colors.white : scheme.surfaceContainerHigh;

	return ThemeData(
		useMaterial3: true,
		colorScheme: scheme,
		scaffoldBackgroundColor: isLight ? const Color(0xFFF6F2FA) : scheme.surface,
		appBarTheme: AppBarThemeData(
			backgroundColor: Colors.transparent,
			surfaceTintColor: Colors.transparent,
			elevation: 0,
			scrolledUnderElevation: 0,
			centerTitle: false,
			titleTextStyle: TextStyle(
				fontSize: 26,
				fontWeight: FontWeight.w800,
				color: scheme.onSurface,
			),
		),
		cardTheme: CardThemeData(
			elevation: 0,
			color: surface,
			surfaceTintColor: Colors.transparent,
			margin: const EdgeInsets.symmetric(vertical: 6),
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
		),
		dialogTheme: DialogThemeData(
			backgroundColor: surface,
			surfaceTintColor: Colors.transparent,
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
		),
		inputDecorationTheme: InputDecorationThemeData(
			filled: true,
			fillColor: isLight ? const Color(0xFFF1ECF6) : scheme.surfaceContainerHighest,
			border: OutlineInputBorder(
				borderRadius: BorderRadius.circular(14),
				borderSide: BorderSide.none,
			),
		),
		navigationBarTheme: NavigationBarThemeData(
			height: 70,
			backgroundColor: surface,
			surfaceTintColor: Colors.transparent,
			indicatorColor: scheme.primaryContainer,
			labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
		),
		floatingActionButtonTheme: FloatingActionButtonThemeData(
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
		),
		chipTheme: ChipThemeData(
			side: BorderSide.none,
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
		),
		listTileTheme: ListTileThemeData(
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
		),
		snackBarTheme: SnackBarThemeData(
			behavior: SnackBarBehavior.floating,
			shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
		),
	);
}