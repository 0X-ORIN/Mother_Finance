import 'package:flutter/foundation.dart';

const _monthNames = [
	'janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho',
	'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro',
];

DateTime firstDayOfMonth(DateTime d) => DateTime(d.year, d.month);

DateTime addMonths(DateTime d, int n) => DateTime(d.year, d.month + n);

bool isSameMonth(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

String monthLabel(DateTime d) {
	final name = _monthNames[d.month - 1];
	return '${name[0].toUpperCase()}${name.substring(1)} de ${d.year}';
}

final selectedMonth = ValueNotifier<DateTime>(firstDayOfMonth(DateTime.now()));