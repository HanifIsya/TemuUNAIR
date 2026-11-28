import 'models.dart';

const String logoAsset = 'assets/images/temu-unair-logo.png';

const String imgEarbuds = 'assets/images/earbuds-found.png';
const String imgTumbler = 'assets/images/tumbler-blue.png';
const String imgWallet = 'assets/images/wallet-brown.png';
const String imgBackpack = 'assets/images/backpack-navy.png';
const String imgStudentId = 'assets/images/student-id.png';

const List<Report> seedReports = [
  Report(
    id: 'TMU-2481',
    type: ReportType.found,
    name: 'AirPods Pro Gen 2',
    category: 'Elektronik',
    color: 'Putih',
    location: 'Perpustakaan Kampus B',
    date: 'Hari ini, 09.40',
    description: 'Ditemukan di meja area baca lantai 2. Casing dan earbuds dalam kondisi baik.',
    status: 'Terverifikasi',
    score: 95,
    image: imgEarbuds,
    owner: 'Dimas Arya',
  ),
  Report(
    id: 'TMU-2474',
    type: ReportType.lost,
    name: 'Tumbler Stainless Biru',
    category: 'Botol minum',
    color: 'Biru',
    location: 'FST UNAIR',
    date: 'Kemarin, 14.20',
    description: 'Tumbler biru navy dengan stiker kecil di bagian bawah.',
    status: 'Aktif',
    score: 87,
    image: imgTumbler,
    owner: 'Rani Nabila',
  ),
  Report(
    id: 'TMU-2466',
    type: ReportType.found,
    name: 'Dompet Kartu Cokelat',
    category: 'Dompet',
    color: 'Cokelat',
    location: 'Kampus C',
    date: '28 Sep, 11.15',
    description: 'Dompet kartu kecil berwarna cokelat.',
    status: 'Menunggu verifikasi',
    score: 76,
    image: imgWallet,
    owner: 'Admin L&F',
  ),
  Report(
    id: 'TMU-2458',
    type: ReportType.lost,
    name: 'Tas Ransel Navy',
    category: 'Tas',
    color: 'Navy',
    location: 'Perpustakaan Pusat',
    date: '27 Sep, 16.10',
    description: 'Tas ransel navy berisi buku kuliah dan alat tulis.',
    status: 'Matched',
    score: 91,
    image: imgBackpack,
    owner: 'Maysha Putri',
  ),
  Report(
    id: 'TMU-2449',
    type: ReportType.found,
    name: 'Kartu Tanda Mahasiswa',
    category: 'Dokumen',
    color: 'Biru',
    location: 'FISIP UNAIR',
    date: '26 Sep, 10.20',
    description: 'Kartu mahasiswa dalam holder biru ditemukan di koridor.',
    status: 'Resolved',
    image: imgStudentId,
    owner: 'Petugas FISIP',
  ),
];

const List<InventoryItem> seedInventory = [
  InventoryItem(
    id: 'INV-091',
    reportId: 'TMU-2481',
    name: 'AirPods Pro Gen 2',
    image: imgEarbuds,
    storage: 'Kampus B • Rak B-12',
    condition: 'Baik',
    status: 'Siap diambil',
  ),
  InventoryItem(
    id: 'INV-088',
    reportId: 'TMU-2449',
    name: 'Kartu Tanda Mahasiswa',
    image: imgStudentId,
    storage: 'FISIP • Lemari A-04',
    condition: 'Baik',
    status: 'Tersimpan',
  ),
  InventoryItem(
    id: 'INV-082',
    reportId: 'TMU-2458',
    name: 'Tas Ransel Navy',
    image: imgBackpack,
    storage: 'Kampus B • Rak B-14',
    condition: 'Baik',
    status: 'Tersimpan',
  ),
  InventoryItem(
    id: 'INV-079',
    reportId: 'TMU-2466',
    name: 'Dompet Kulit Cokelat',
    image: imgWallet,
    storage: 'Kampus B • Lemari C-02',
    condition: 'Baik',
    status: 'Tersimpan',
  ),
];

const Map<String, Conversation> conversationMeta = {
  'dimas': Conversation(
    id: 'dimas',
    name: 'Dimas Arya Pratama',
    initials: 'DA',
    affiliation: 'Fakultas Vokasi',
    itemId: 'TMU-2481',
    itemName: 'AirPods Pro Gen 2',
    itemImage: imgEarbuds,
    reportStatus: 'Terverifikasi',
    transactionStatus: 'Menunggu Jadwal',
    preview: 'Kita bisa atur serah terima di Pos Satpam.',
    time: '10.28',
    unread: 2,
  ),
  'rani': Conversation(
    id: 'rani',
    name: 'Rani Nabila Putri',
    initials: 'RN',
    affiliation: 'Fakultas Sains dan Teknologi',
    itemId: 'TMU-2474',
    itemName: 'Tumbler Stainless Biru',
    itemImage: imgTumbler,
    reportStatus: 'Matched',
    transactionStatus: 'Aktif',
    preview: 'Saya menemukan stiker kecil di bagian bawah.',
    time: 'Kemarin',
    unread: 0,
  ),
  'satria': Conversation(
    id: 'satria',
    name: 'Satria Wibowo',
    initials: 'SW',
    affiliation: 'Fakultas Hukum',
    itemId: 'TMU-2449',
    itemName: 'Kartu Tanda Mahasiswa',
    itemImage: imgStudentId,
    reportStatus: 'In Progress',
    transactionStatus: 'Terjadwal',
    preview: 'Sampai bertemu di Lobby FISIP pukul 14.00.',
    time: 'Sen',
    unread: 1,
  ),
};

const List<Message> seedDimasMessages = [
  Message(
    id: 1,
    mine: false,
    text: 'Halo, saya menemukan AirPods di meja baca perpustakaan. Apakah ada ciri khusus?',
    time: '10.24',
  ),
  Message(
    id: 2,
    mine: true,
    text: 'Ada ukiran kecil “M” di bagian bawah casing. Bisa dicek?',
    time: '10.26',
  ),
  Message(
    id: 3,
    mine: false,
    text: 'Ada, cocok. Kita bisa atur serah terima di Pos Satpam Kampus B.',
    time: '10.28',
  ),
];

const List<Message> seedRaniMessages = [
  Message(
    id: 1,
    mine: false,
    text: 'Halo, saya melihat laporan tumbler biru milikmu.',
    time: 'Kemarin, 14.10',
  ),
  Message(
    id: 2,
    mine: false,
    text: 'Saya menemukan stiker kecil di bagian bawah. Apakah itu ciri barangmu?',
    time: 'Kemarin, 14.12',
  ),
  Message(
    id: 3,
    mine: true,
    text: 'Betul, ada stiker berbentuk awan. Terima kasih sudah menghubungi.',
    time: 'Kemarin, 14.18',
  ),
];

const List<Message> seedSatriaMessages = [
  Message(
    id: 1,
    mine: true,
    text: 'Apakah kartu mahasiswa masih disimpan di kantor FISIP?',
    time: 'Sen, 09.12',
  ),
  Message(
    id: 2,
    mine: false,
    text:
        'Masih. Saya sudah menjadwalkan penyerahan di Lobby FISIP pukul 14.00.',
    time: 'Sen, 09.18',
  ),
];

const List<AppNotification> seedNotifications = [
  AppNotification(
    id: 1,
    type: 'match',
    title: 'Kecocokan baru 95%',
    text: 'AirPods Pro Gen 2 cocok dengan laporanmu.',
    unread: true,
  ),
  AppNotification(
    id: 2,
    type: 'chat',
    title: 'Pesan dari Dimas',
    text: 'Kita bisa atur serah terima.',
    unread: true,
  ),
  AppNotification(
    id: 3,
    type: 'appointment',
    title: 'Jadwal disetujui',
    text: 'Serah terima dijadwalkan 12 Oktober.',
    unread: false,
  ),
];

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
    'Kenali platform Lost & Found resmi untuk komunitas UNAIR.',
    'sparkle',
  ),
};
