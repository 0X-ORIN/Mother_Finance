import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';

class AccountPicker extends StatelessWidget {
	const AccountPicker({
		super.key,
		required this.accounts,
		required this.selectedId,
		required this.onSelected,
		required this.onToggleFavorite,
    this.placeholder = 'Escolher banco / conta',
	});
  
	final List<FinancialAccount> accounts;
	final int? selectedId;
	final ValueChanged<FinancialAccount> onSelected;
	final ValueChanged<FinancialAccount> onToggleFavorite;
  final String placeholder;

	@override
	Widget build(BuildContext context) {
		final selected = accounts.where((a) => a.id == selectedId).firstOrNull;
		return MenuAnchor(
			alignmentOffset: const Offset(0, 4),
			style: const MenuStyle(
				maximumSize: WidgetStatePropertyAll(Size(double.infinity, 240)),
			),
			menuChildren: [
				for (final a in accounts)
					MenuItemButton(
						onPressed: () => onSelected(a),
						trailingIcon: IconButton(
							icon: Icon(a.isFavorite ? Icons.star : Icons.star_border),
							onPressed: () => onToggleFavorite(a),
						),
						child: Text(a.name),
					),
			],
			builder: (context, controller, child) => OutlinedButton(
				onPressed: () => controller.isOpen ? controller.close() : controller.open(),
        child: Text(selected?.name ?? placeholder),
			),
		);
	}
}