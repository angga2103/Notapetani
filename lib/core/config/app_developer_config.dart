class DonationWallet {
  const DonationWallet({
    required this.name,
    required this.number,
    required this.subtitle,
  });

  final String name;
  final String number;
  final String subtitle;
}

class AppDeveloperConfig {
  AppDeveloperConfig._();

  static const String appName = 'Nota Petani';
  static const String appVersion = '2.0.0';
  static const String developerNames = 'Mas Angga / Mas Ansor';
  static const String developerRole = 'Developer Aplikasi Nota Petani.';
  static const String whatsappDisplay = '081775700114';
  static const String whatsappE164 = '6281775700114';
  static const String supportIntro =
      'Jika aplikasi Nota Petani bermanfaat dan membantu aktivitas usaha lapak/hasil bumi Anda, '
      'kami mengajak Anda untuk ikut mendukung pengembangan aplikasi ini melalui donasi sukarela.\n\n'
      'Dukungan Anda sangat berarti untuk membantu kami terus melakukan perbaikan, '
      'menghadirkan fitur-fitur baru, meningkatkan stabilitas cetak thermal, dan menjaga aplikasi ini agar semakin baik.\n\n'
      'Tidak ada kewajiban untuk berdonasi. Menggunakan aplikasi, memberikan masukan, '
      'dan membagikannya kepada sesama pelaku usaha tani juga merupakan dukungan yang sangat berharga bagi kami.\n\n'
      'Terima kasih telah menjadi bagian dari perjalanan pengembangan Nota Petani.';

  static const List<DonationWallet> donationWallets = [
    DonationWallet(
      name: 'DANA',
      number: whatsappDisplay,
      subtitle: 'Transfer saldo DANA ke nomor developer',
    ),
    DonationWallet(
      name: 'GoPay',
      number: whatsappDisplay,
      subtitle: 'Transfer saldo GoPay ke nomor developer',
    ),
    DonationWallet(
      name: 'ShopeePay',
      number: whatsappDisplay,
      subtitle: 'Transfer saldo ShopeePay ke nomor developer',
    ),
  ];
}
