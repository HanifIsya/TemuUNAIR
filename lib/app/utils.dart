const List<String> _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String formatIndonesianDate(DateTime date) {
  return '${date.day} ${_months[date.month - 1]} ${date.year}';
}

String formatTime(DateTime time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  return '$h.$m';
}

String formatLogTime(Object? value) {
  final at = DateTime.tryParse(value?.toString() ?? '');
  if (at == null) return '—';
  final wib = at.toUtc().add(const Duration(hours: 7));
  return '${formatIndonesianDate(wib)}, ${formatTime(wib)} WIB';
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final letters = parts.where((p) => p.isNotEmpty).map((p) => p[0]).join();
  return letters.length > 2 ? letters.substring(0, 2) : letters;
}
