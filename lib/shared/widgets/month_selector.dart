import 'package:material_ui/material_ui.dart';

import '../utilities/month.dart';

class MonthSelector extends StatelessWidget {
	const MonthSelector({super.key, required this.month, required this.onChanged});

	final DateTime month;
	final ValueChanged<DateTime> onChanged;

	@override
	Widget build(BuildContext context) {
		return Row(
			mainAxisAlignment: MainAxisAlignment.center,
			children: [
				IconButton(
					tooltip: 'Mês anterior',
					icon: const Icon(Icons.chevron_left),
					onPressed: () => onChanged(addMonths(month, -1)),
				),
				SizedBox(
					width: 200,
					child: Text(
						monthLabel(month),
						textAlign: TextAlign.center,
						style: Theme.of(context).textTheme.titleMedium,
					),
				),
				IconButton(
					tooltip: 'Próximo mês',
					icon: const Icon(Icons.chevron_right),
					onPressed: () => onChanged(addMonths(month, 1)),
				),
			],
		);
	}
}