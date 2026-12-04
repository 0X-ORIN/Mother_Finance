import 'package:material_ui/material_ui.dart';

import '../../core/database/tables.dart';
import '../utilities/scope_filter.dart';

class ScopeSelector extends StatelessWidget {
	const ScopeSelector({super.key});

	@override
	Widget build(BuildContext context) {
		return ValueListenableBuilder<Scope?>(
			valueListenable: selectedScope,
			builder: (context, scope, _) => Center(
				child: SegmentedButton<Scope?>(
					segments: const [
						ButtonSegment(value: null, label: Text('Todos')),
						ButtonSegment(value: Scope.personal, label: Text('Pessoal')),
						ButtonSegment(value: Scope.business, label: Text('Comercial')),
					],
					selected: {scope},
					onSelectionChanged: (s) => selectedScope.value = s.first,
				),
			),
		);
	}
}