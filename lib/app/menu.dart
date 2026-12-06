const String logoAsset = 'assets/images/temu-unair-logo.png';

class MenuInfo {
  final String title;
  final String subtitle;
  final String icon;

  const MenuInfo(this.title, this.subtitle, this.icon);
}

const Map<String, MenuInfo> menuMap = {
  'my-lost': MenuInfo(
    'Laporan kehilangan',
    'Pantau semua laporan barang hilangmu.',
    'search',
  ),
  'my-found': MenuInfo(
    'Laporan temuan',
    'Kelola barang yang sudah kamu temukan.',
    'box',
  ),
  'saved': MenuInfo(
    'Barang tersimpan',
    'Koleksi barang yang ingin kamu pantau.',
    'bookmark',
  ),
  'transactions': MenuInfo(
    'Riwayat transaksi',
    'Semua aktivitas verifikasi dan serah terima.',
    'file',
  ),
  'handovers': MenuInfo(
    'Riwayat serah terima',
    'Barang yang berhasil dikembalikan.',
    'shield',
  ),
  'edit-profile': MenuInfo(
    'Edit profil',
    'Perbarui informasi profil akun UNAIR.',
    'user',
  ),
  'settings': MenuInfo(
    'Pengaturan akun',
    'Atur notifikasi, keamanan, dan preferensi.',
    'settings',
  ),
  'help': MenuInfo(
    'Pusat bantuan',
    'Temukan jawaban atau hubungi petugas.',
    'help',
  ),
  'privacy': MenuInfo(
    'Privasi & keamanan',
    'Pelajari bagaimana data dan identitasmu dilindungi.',
    'lock',
  ),
  'about': MenuInfo(
    'Tentang Temu UNAIR',
    'Kenali platform Lost & Found untuk komunitas UNAIR.',
    'sparkle',
  ),
};
