String formatCents(int cents) {
	final negative = cents < 0;
	final abs = cents.abs();
	final reais = (abs ~/ 100).toString();
	final centavos = (abs % 100).toString().padLeft(2, '0');
	final comPontos = reais.replaceAllMapped(
		RegExp(r'\B(?=(\d{3})+(?!\d))'),
		(m) => '.',
	);
	return '${negative ? '-' : ''}R\$ $comPontos,$centavos';
}

int? parseCents(String input) {
	final text = input.trim().replaceAll('R\$', '').replaceAll(' ', '').replaceAll('.', '');
	final match = RegExp(r'^(\d+)(?:,(\d{1,2}))?$').firstMatch(text);
	if (match == null) return null;
	final reais = int.parse(match.group(1)!);
	final cents = int.parse((match.group(2) ?? '0').padRight(2, '0'));
	return reais * 100 + cents;
}