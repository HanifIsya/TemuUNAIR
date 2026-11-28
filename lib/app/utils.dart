import 'seed.dart';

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

String imageForCategory(String category, {bool fallbackBackpack = true}) {
  switch (category) {
    case 'Botol minum':
      return imgTumbler;
    case 'Dokumen':
      return imgStudentId;
    case 'Aksesoris':
    case 'Aksesori':
      return imgWallet;
    case 'Dompet':
      return imgWallet;
    case 'Elektronik':
      return imgEarbuds;
    case 'Tas':
      return imgBackpack;
    default:
      return fallbackBackpack ? imgBackpack : imgBackpack;
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final letters = parts.where((p) => p.isNotEmpty).map((p) => p[0]).join();
  return letters.length > 2 ? letters.substring(0, 2) : letters;
}
