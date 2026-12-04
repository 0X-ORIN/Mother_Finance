String formatDate(DateTime d) {
	final day = d.day.toString().padLeft(2, '0');
	final month = d.month.toString().padLeft(2, '0');
	return '$day/$month/${d.year}';
}

int daysUntil(DateTime due, {DateTime? from}) {
	final now = from ?? DateTime.now();
	final a = DateTime.utc(due.year, due.month, due.day);
	final b = DateTime.utc(now.year, now.month, now.day);
	return a.difference(b).inDays;
}