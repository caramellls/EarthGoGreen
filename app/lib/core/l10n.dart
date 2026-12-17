import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class L10n {
  const L10n(this.languageCode);

  final String languageCode;

  static L10n of(BuildContext context) {
    return Localizations.of<L10n>(context, L10n) ?? const L10n('id');
  }

  static const delegate = _L10nDelegate();

  static const supportedLocales = [Locale('id'), Locale('en')];

  String t(String key) {
    final entry = _strings[key];
    if (entry == null) return key;
    return entry[languageCode] ?? entry['id'] ?? key;
  }

  static const Map<String, Map<String, String>> _strings = {
    'appName': {'id': 'EarthGoGreen', 'en': 'EarthGoGreen'},
    'tagline': {
      'id': 'Kenali sampahmu, ubah jadi berkah.',
      'en': 'Know your waste, turn it into value.',
    },
    'welcomeBack': {'id': 'Selamat datang kembali', 'en': 'Welcome back'},
    'loginSubtitle': {
      'id': 'Masuk untuk mulai memilah dan mendaur ulang.',
      'en': 'Sign in to start sorting and recycling.',
    },
    'email': {'id': 'Email', 'en': 'Email'},
    'password': {'id': 'Kata sandi', 'en': 'Password'},
    'name': {'id': 'Nama', 'en': 'Name'},
    'login': {'id': 'Masuk', 'en': 'Sign in'},
    'register': {'id': 'Daftar', 'en': 'Sign up'},
    'createAccount': {'id': 'Buat akun', 'en': 'Create account'},
    'registerSubtitle': {
      'id': 'Mulai perjalanan hijau kamu hari ini.',
      'en': 'Start your green journey today.',
    },
    'alreadyHaveAccount': {
      'id': 'Sudah punya akun? Masuk',
      'en': 'Already have an account? Sign in',
    },
    'dontHaveAccount': {
      'id': 'Belum punya akun? Daftar',
      'en': "Don't have an account? Sign up",
    },
    'continueWithGoogle': {
      'id': 'Lanjut dengan Google',
      'en': 'Continue with Google',
    },
    'fillAllFields': {
      'id': 'Lengkapi semua kolom terlebih dahulu.',
      'en': 'Please fill in all fields.',
    },
    'passwordMin': {
      'id': 'Kata sandi minimal 8 karakter.',
      'en': 'Password must be at least 8 characters.',
    },
    'loginFailed': {'id': 'Gagal masuk', 'en': 'Sign in failed'},
    'registerFailed': {'id': 'Gagal mendaftar', 'en': 'Sign up failed'},
    'googleSoon': {
      'id': 'Google Sign-In belum dikonfigurasi. Gunakan email dan kata sandi.',
      'en': 'Google Sign-In is not configured yet. Use email and password.',
    },
    'googleFailed': {
      'id': 'Gagal masuk dengan Google. Coba lagi.',
      'en': 'Google sign in failed. Please try again.',
    },
    'googleClientConfig': {
      'id': 'Google Sign-In belum cocok: server client ID harus client ID tipe Web application, dan SHA-1 APK harus terdaftar di client Android.',
      'en': 'Google Sign-In is misconfigured: the server client ID must be a Web application client, and the APK SHA-1 must be registered on the Android client.',
    },
    'googleErrorTitle': {
      'id': 'Google Sign-In gagal',
      'en': 'Google Sign-In failed',
    },
    'googleErrorHelp': {
      'id': 'Detail di atas berasal langsung dari Google. Kirimkan teks itu saat melapor agar client ID dan SHA-1 bisa dicek.',
      'en': 'The detail above comes directly from Google. Include that text when reporting so the client ID and SHA-1 can be checked.',
    },
    'googleUnsupported': {
      'id': 'Google Sign-In tidak didukung di perangkat ini.',
      'en': 'Google Sign-In is not supported on this device.',
    },
    'googleNoToken': {
      'id': 'Google tidak mengirim ID token. Pastikan client ID tipe Web dipakai sebagai server client ID.',
      'en': 'Google did not return an ID token. Make sure a Web client ID is set as the server client ID.',
    },
    'googleSignupTitle': {
      'id': 'Lengkapi akun Google',
      'en': 'Complete your Google account',
    },
    'googleSignupSubtitle': {
      'id': 'Email sudah terisi dari Google. Buat kata sandi agar kamu bisa masuk tanpa Google juga.',
      'en': 'Your Google email is filled in. Create a password so you can sign in without Google too.',
    },
    'googleEmailVerified': {
      'id': 'Email terverifikasi Google',
      'en': 'Email verified by Google',
    },
    'newPassword': {'id': 'Kata sandi baru', 'en': 'New password'},
    'retypePassword': {'id': 'Ulangi kata sandi', 'en': 'Retype password'},
    'passwordMismatch': {
      'id': 'Kata sandi dan ulangi kata sandi tidak sama.',
      'en': 'Password and retype password do not match.',
    },
    'finishGoogleSignup': {'id': 'Buat akun', 'en': 'Create account'},
    'googleSignupFailed': {
      'id': 'Gagal menyelesaikan pendaftaran Google.',
      'en': 'Could not complete Google sign up.',
    },
    'greeting': {'id': 'Halo', 'en': 'Hi'},
    'homeSubtitle': {
      'id': 'Siap memilah sampah hari ini?',
      'en': 'Ready to sort some waste today?',
    },
    'points': {'id': 'poin', 'en': 'points'},
    'level': {'id': 'Level', 'en': 'Level'},
    'scanNow': {'id': 'Scan Sampah', 'en': 'Scan Waste'},
    'scanSubtitle': {
      'id': 'Foto → kenali → daur ulang',
      'en': 'Snap → identify → recycle',
    },
    'guideTitle': {'id': 'Panduan Pilah', 'en': 'Sorting Guide'},
    'guideSubtitle': {
      'id': 'Kenali 5 kategori sampah',
      'en': 'Get to know the 5 waste categories',
    },
    'recentScans': {'id': 'Scan terakhir', 'en': 'Recent scans'},
    'seeAll': {'id': 'Lihat semua', 'en': 'See all'},
    'noScans': {
      'id': 'Belum ada scan. Yuk mulai yang pertama!',
      'en': 'No scans yet. Start your first one!',
    },
    'challenge': {'id': 'Tantangan hari ini', 'en': "Today's challenge"},
    'scanTitle': {'id': 'Scan Sampah', 'en': 'Scan Waste'},
    'scanPageSubtitle': {
      'id': 'Ambil foto sampah, biar AI yang mengenali jenisnya.',
      'en': 'Take a photo and let AI identify the waste type.',
    },
    'takePhoto': {'id': 'Ambil Foto', 'en': 'Take Photo'},
    'chooseGallery': {'id': 'Pilih dari Galeri', 'en': 'Choose from Gallery'},
    'analyze': {'id': 'Analisis dengan AI', 'en': 'Analyze with AI'},
    'analyzing': {'id': 'Menganalisis sampah...', 'en': 'Analyzing waste...'},
    'analysisFailed': {
      'id': 'Analisis gagal. Coba lagi atau gunakan mode offline.',
      'en': 'Analysis failed. Try again or use offline mode.',
    },
    'offlineMode': {'id': 'Mode Offline', 'en': 'Offline Mode'},
    'offlineTitle': {
      'id': 'Tetap bisa, tanpa internet',
      'en': 'Still works, even offline',
    },
    'offlineDesc': {
      'id': 'Pilih kategori sampah yang paling sesuai. Panduan dan tips tetap tersedia dari dataset lokal.',
      'en': 'Choose the closest waste category. Guides and tips are still available from the local dataset.',
    },
    'chooseCategory': {'id': 'Pilih kategori', 'en': 'Choose a category'},
    'viewGuide': {'id': 'Lihat panduan', 'en': 'View guide'},
    'scanAgain': {'id': 'Scan Lagi', 'en': 'Scan Again'},
    'save': {'id': 'Simpan', 'en': 'Save'},
    'confidence': {'id': 'keyakinan', 'en': 'confidence'},
    'whyCategory': {'id': 'Kenapa kategori ini?', 'en': 'Why this category?'},
    'ideas': {'id': 'Ide Daur Ulang', 'en': 'Recycling Ideas'},
    'pointsEarned': {'id': 'poin masuk!', 'en': 'points earned!'},
    'offlineBadge': {'id': 'Hasil Offline', 'en': 'Offline Result'},
    'offlineResultNote': {
      'id': 'Hasil offline tidak menambah poin. Coba online untuk hasil AI lengkap.',
      'en':
          'Offline results do not earn points. Go online for full AI results.',
    },
    'imageError': {
      'id': 'Gambar tidak bisa dibaca.',
      'en': 'Unable to read the image.',
    },
    'selectImageFirst': {
      'id': 'Pilih foto sampah terlebih dahulu.',
      'en': 'Please choose a waste photo first.',
    },
    'educationTitle': {'id': 'Edukasi', 'en': 'Education'},
    'educationSubtitle': {
      'id': 'Belajar pilah sampah dengan bahasa yang mudah.',
      'en': 'Learn waste sorting in plain language.',
    },
    'searchHint': {
      'id': 'Cari artikel edukasi...',
      'en': 'Search education articles...',
    },
    'all': {'id': 'Semua', 'en': 'All'},
    'articles': {'id': 'Artikel', 'en': 'Articles'},
    'tutorials': {'id': 'Tutorial', 'en': 'Tutorials'},
    'noResults': {
      'id': 'Belum ada konten yang cocok.',
      'en': 'No matching content yet.',
    },
    'offlineContentNote': {
      'id': 'Menampilkan konten offline yang tersimpan di aplikasi.',
      'en': 'Showing offline content bundled with the app.',
    },
    'learnDataTitle': {'id': 'Data & Sumber', 'en': 'Data & Sources'},
    'learnDataSubtitle': {
      'id': 'Angka pengelolaan sampah dan referensi yang dipakai aplikasi.',
      'en': 'Waste management figures and references used by the app.',
    },
    'viewDataSources': {
      'id': 'Lihat data & sumber',
      'en': 'View data & sources',
    },
    'dataSnapshotTitle': {
      'id': 'Ringkasan nasional',
      'en': 'National snapshot',
    },
    'wasteGenerated': {'id': 'Timbulan sampah', 'en': 'Waste generated'},
    'wasteManaged': {'id': 'Sampah terkelola', 'en': 'Waste managed'},
    'wasteUnmanaged': {'id': 'Belum terkelola', 'en': 'Unmanaged'},
    'tonPerDay': {'id': 'ton/hari', 'en': 'tons/day'},
    'regenciesWithData': {
      'id': 'Kab/kota dengan data',
      'en': 'Districts/cities with data',
    },
    'snapshotLabel': {'id': 'Snapshot', 'en': 'Snapshot'},
    'dataQualityTitle': {
      'id': 'Catatan kualitas data',
      'en': 'Data quality note',
    },
    'dataQualityBody': {
      'id': 'Angka SIPSN berasal dari pelaporan kabupaten/kota, bukan survei independen. Pejabat KLH/BPLH menyebut masih ada kesenjangan cukup besar antara data SIPSN dan kondisi lapangan. Total nasional antartahun di media juga sangat bervariasi. Pakai SIPSN untuk melihat tren dan proporsi, bukan sebagai angka mutlak.',
      'en': 'SIPSN figures come from district/city reporting, not an independent survey. KLH/BPLH officials acknowledge a sizable gap between SIPSN data and field conditions. National totals reported in the media also vary widely between years. Use SIPSN for trends and proportions, not absolute figures.',
    },
    'nationalMethodNote': {
      'id': 'Angka nasional dijumlahkan dari {n} kabupaten/kota yang punya timbulan dan % terkelola; baris kosong diabaikan. Kartu KPI situs dibulatkan sehingga bisa berbeda tipis.',
      'en': 'National figures are summed from {n} districts/cities with waste-generation and managed-percentage values; empty rows are ignored. The site KPI cards are rounded and may differ slightly.',
    },
    'provinceBreakdown': {
      'id': 'Timbulan per provinsi',
      'en': 'Waste by province',
    },
    'provinceBreakdownNote': {
      'id': '8 provinsi dengan timbulan terbesar. Buka SIPSN untuk tabel lengkap.',
      'en': 'Eight provinces with the largest waste generation. Open SIPSN for the full table.',
    },
    'referencesTitle': {
      'id': 'Referensi & sumber data',
      'en': 'References & data sources',
    },
    'referencesSubtitle': {
      'id': 'Sumber yang dipakai untuk konteks nasional dan internasional.',
      'en': 'Sources used for national and international context.',
    },
    'nationalScope': {'id': 'Dalam negeri', 'en': 'Indonesia'},
    'internationalScope': {'id': 'Luar negeri', 'en': 'International'},
    'allScopes': {'id': 'Semua', 'en': 'All'},
    'openSource': {'id': 'Buka sumber', 'en': 'Open source'},
    'openSourceLink': {'id': 'Buka', 'en': 'Open'},
    'dataFooterNote': {
      'id': 'Data diperbarui manual dari sumber publik. Angka dapat berubah sewaktu-waktu.',
      'en': 'Data is refreshed manually from public sources. Figures may change over time.',
    },
    'source': {'id': 'Sumber', 'en': 'Source'},
    'tips': {'id': 'Tips', 'en': 'Tips'},
    'relatedTutorials': {'id': 'Tutorial terkait', 'en': 'Related tutorials'},
    'tutorial': {'id': 'Tutorial', 'en': 'Tutorial'},
    'tools': {'id': 'Alat & bahan', 'en': 'Tools & materials'},
    'materials': {'id': 'Bahan', 'en': 'Materials'},
    'steps': {'id': 'Langkah', 'en': 'Steps'},
    'markComplete': {'id': 'Tandai Selesai', 'en': 'Mark as Complete'},
    'completed': {'id': 'Selesai', 'en': 'Completed'},
    'minutes': {'id': 'menit', 'en': 'minutes'},
    'difficulty': {'id': 'Kesulitan', 'en': 'Difficulty'},
    'pointsReward': {'id': 'Poin', 'en': 'Points'},
    'needOnline': {
      'id': 'Butuh koneksi untuk menyelesaikan tutorial.',
      'en': 'An internet connection is needed to complete the tutorial.',
    },
    'settingsTitle': {'id': 'Pengaturan', 'en': 'Settings'},
    'account': {'id': 'Akun', 'en': 'Account'},
    'profile': {'id': 'Profil', 'en': 'Profile'},
    'editName': {'id': 'Ubah nama', 'en': 'Edit name'},
    'nameUpdated': {'id': 'Nama berhasil diperbarui.', 'en': 'Name updated.'},
    'language': {'id': 'Bahasa', 'en': 'Language'},
    'indonesian': {'id': 'Indonesia', 'en': 'Indonesian'},
    'english': {'id': 'Inggris', 'en': 'English'},
    'theme': {'id': 'Tema', 'en': 'Theme'},
    'defaultTheme': {'id': 'Default (Sistem)', 'en': 'Default (System)'},
    'darkTheme': {'id': 'Gelap', 'en': 'Dark'},
    'darkModeDesc': {
      'id': 'Latar gelap, nyaman malam',
      'en': 'Dark background, easy at night',
    },
    'lightTheme': {'id': 'Putih', 'en': 'White'},
    'lightModeDesc': {
      'id': 'Latar putih, hijau segar',
      'en': 'White background, fresh green',
    },
    'materialLabel': {'id': 'Bahan utama', 'en': 'Main material'},
    'detectedTextLabel': {'id': 'Teks terdeteksi', 'en': 'Detected text'},
    'detectedObjectsTitle': {
      'id': 'Objek terdeteksi',
      'en': 'Detected objects',
    },
    'detectionBoxes': {'id': 'Kotak deteksi', 'en': 'Detection boxes'},
    'hideBoxes': {'id': 'Sembunyikan kotak', 'en': 'Hide boxes'},
    'showBoxes': {'id': 'Tampilkan kotak', 'en': 'Show boxes'},
    'recyclabilityLabel': {'id': 'Daya daur ulang', 'en': 'Recyclability'},
    'recyclabilityReusable': {'id': 'Dapat dipakai ulang', 'en': 'Reusable'},
    'recyclabilityRecyclable': {'id': 'Dapat didaur ulang', 'en': 'Recyclable'},
    'recyclabilityCompostable': {'id': 'Dapat dikompos', 'en': 'Compostable'},
    'recyclabilityHazardous': {'id': 'Limbah B3', 'en': 'Hazardous waste'},
    'recyclabilityResidual': {'id': 'Residu', 'en': 'Residual'},
    'ocrConfidence': {'id': 'Keyakinan OCR', 'en': 'OCR confidence'},
    'noTextDetected': {
      'id': 'Tidak ada teks terbaca',
      'en': 'No text detected',
    },
    'objectNumber': {'id': 'Objek', 'en': 'Object'},
    'toolsLabel': {'id': 'Alat', 'en': 'Tools'},
    'howToMake': {'id': 'Cara membuat', 'en': 'How to make it'},
    'safetyNote': {'id': 'Keselamatan', 'en': 'Safety'},
    'ideaDetailTitle': {'id': 'Ide Daur Ulang', 'en': 'Recycling Idea'},
    'article': {'id': 'Artikel', 'en': 'Article'},
    'appSection': {'id': 'Aplikasi', 'en': 'App'},
    'aboutApp': {'id': 'Tentang Aplikasi', 'en': 'About App'},
    'appVersion': {'id': 'Versi Aplikasi', 'en': 'App Version'},
    'privacy': {'id': 'Kebijakan Privasi', 'en': 'Privacy Policy'},
    'dataSources': {
      'id': 'Sumber Data & Lisensi',
      'en': 'Data Sources & Licenses',
    },
    'deleteAccount': {'id': 'Hapus Akun', 'en': 'Delete Account'},
    'deleteAccountConfirm': {
      'id': 'Hapus akun dan semua data? Tindakan ini tidak bisa dibatalkan.',
      'en': 'Delete your account and all data? This cannot be undone.',
    },
    'deleted': {'id': 'Akun berhasil dihapus.', 'en': 'Account deleted.'},
    'logout': {'id': 'Keluar', 'en': 'Sign out'},
    'logoutConfirm': {
      'id': 'Yakin ingin keluar dari akun?',
      'en': 'Are you sure you want to sign out?',
    },
    'securityTitle': {'id': 'Keamanan & Izin', 'en': 'Security & Permissions'},
    'securitySubtitle': {
      'id': 'Izin, data, dan praktik keamanan.',
      'en': 'Permissions, data, and security practices.',
    },
    'securityIntro': {
      'id': 'EarthGoGreen hanya meminta izin yang benar-benar dipakai fiturnya. Tidak ada akses kamera, lokasi, atau file di latar belakang.',
      'en': 'EarthGoGreen only requests permissions its features actually use. There is no background access to camera, location, or files.',
    },
    'securityPermissionsTitle': {'id': 'Izin aplikasi', 'en': 'App permissions'},
    'securityPermCameraTitle': {'id': 'Kamera', 'en': 'Camera'},
    'securityPermCameraBody': {
      'id': 'Dipakai saat kamu memotret sampah atau memindai barcode. Kamu juga bisa memilih foto dari galeri tanpa izin kamera.',
      'en': 'Used when you take a photo of waste or scan a barcode. You can also pick a photo from the gallery without camera permission.',
    },
    'securityPermLocationTitle': {
      'id': 'Lokasi saat dipakai',
      'en': 'Location while in use',
    },
    'securityPermLocationBody': {
      'id': 'Hanya aktif setelah kamu menekan "Gunakan lokasi saya" untuk mengurutkan bank sampah terdekat. Tidak ada pelacakan di latar belakang.',
      'en': 'Only active after you tap "Use my location" to sort nearby waste banks. No background tracking.',
    },
    'securityPermInternetTitle': {'id': 'Internet', 'en': 'Internet'},
    'securityPermInternetBody': {
      'id': 'Dipakai untuk login, scan AI, bank sampah, dan mengirim laporan Kontak. Koneksi memakai HTTPS.',
      'en': 'Used for sign-in, AI scans, waste banks, and sending Contact reports. Connections use HTTPS.',
    },
    'securityDataTitle': {'id': 'Perlindungan data', 'en': 'Data protection'},
    'securityDataBody': {
      'id': 'Token login disimpan terenkripsi di Android Keystore. Backup dan transfer data aplikasi dinonaktifkan, dan lalu lintas HTTP biasa ditolak.',
      'en': 'Sign-in tokens are stored encrypted in Android Keystore. App backup and device transfer are disabled, and plain HTTP traffic is rejected.',
    },
    'securityControlTitle': {
      'id': 'Kamu yang memegang kendali',
      'en': 'You stay in control',
    },
    'securityControlBody': {
      'id': 'Izin bisa dicabut kapan saja lewat Pengaturan Android. Kamu juga bisa menghapus akun beserta data dari halaman Pengaturan aplikasi.',
      'en': 'Permissions can be revoked anytime in Android Settings. You can also delete your account and data from the app Settings page.',
    },
    'securityContactNote': {
      'id': 'Ada pertanyaan tentang izin atau data? Gunakan formulir Bantuan & Kontak di halaman Pengaturan.',
      'en': 'Questions about permissions or data? Use the Help & Contact form on the Settings page.',
    },
    'aboutTitle': {'id': 'Tentang Aplikasi', 'en': 'About App'},
    'aboutDescription': {
      'id': 'EarthGoGreen membantu kamu mengenali sampah, memahami cara memilah, dan menemukan ide daur ulang yang praktis. Hasil AI dilengkapi panduan lokal agar tetap berguna saat offline.',
      'en': 'EarthGoGreen helps you identify waste, understand how to sort it, and find practical recycling ideas. AI results are backed by local guides so they remain useful offline.',
    },
    'sourcesTitle': {
      'id': 'Sumber Data & Lisensi',
      'en': 'Data Sources & Licenses',
    },
    'licenses': {'id': 'Lisensi Open Source', 'en': 'Open Source Licenses'},
    'versionLabel': {'id': 'Versi', 'en': 'Version'},
    'thanks': {'id': 'Terima kasih!', 'en': 'Thank you!'},
    'privacyText': {
      'id': 'Kami menyimpan email, nama, foto profil, dan riwayat scan untuk menjalankan layanan. Gambar scan hanya dapat diakses oleh pemilik akun. Kamu bisa menghapus akun dan data kapan saja dari halaman Pengaturan. Untuk pertanyaan, permintaan data, atau keluhan, isi formulir Kontak di halaman Pengaturan.',
      'en': 'We store your email, name, profile photo, and scan history to run the service. Scan images are accessible only to the account owner. You can delete your account and data anytime from Settings. For questions, data requests, or complaints, use the Contact form on the Settings page.',
    },
    'helpContact': {'id': 'Bantuan & Kontak', 'en': 'Help & Contact'},
    'helpContactSubtitle': {
      'id': 'Kirim pertanyaan, permintaan data, atau keluhan.',
      'en': 'Send a question, data request, or complaint.',
    },
    'contactTitle': {'id': 'Kontak', 'en': 'Contact'},
    'contactSubtitle': {
      'id': 'Ada pertanyaan, permintaan data, atau keluhan? Isi email dan deskripsi di bawah, lalu kirim. Laporan akan diterima tim EarthGoGreen.',
      'en': 'Have a question, data request, or complaint? Enter your email and a description below, then send it. The EarthGoGreen team will receive your report.',
    },
    'contactDescriptionLabel': {
      'id': 'Deskripsi keluhan atau bantuan',
      'en': 'Complaint or help description',
    },
    'contactDescriptionHint': {
      'id': 'Tuliskan apa yang kamu butuhkan atau keluhan yang kamu alami, misalnya saat scan gagal, login bermasalah, atau data yang ingin dihapus.',
      'en': 'Describe what you need or the problem you experienced, for example a failed scan, a login issue, or data you want removed.',
    },
    'contactSend': {'id': 'Kirim laporan', 'en': 'Send report'},
    'contactSuccessTitle': {'id': 'Laporan terkirim', 'en': 'Report sent'},
    'contactSuccessBody': {
      'id': 'Terima kasih. Laporanmu sudah diterima dan akan ditindaklanjuti tim EarthGoGreen.',
      'en': 'Thank you. Your report has been received and the EarthGoGreen team will follow up.',
    },
    'contactAnother': {'id': 'Kirim laporan lain', 'en': 'Send another report'},
    'contactTicket': {'id': 'Nomor tiket', 'en': 'Ticket number'},
    'contactEmailInvalid': {
      'id': 'Format email tidak valid.',
      'en': 'Invalid email format.',
    },
    'contactDescriptionTooShort': {
      'id': 'Deskripsi minimal 10 karakter.',
      'en': 'Description must be at least 10 characters.',
    },
    'contactDescriptionTooLong': {
      'id': 'Deskripsi maksimal 4000 karakter.',
      'en': 'Description must be at most 4000 characters.',
    },
    'contactPrivacyNote': {
      'id':
          'Email dan deskripsi hanya dipakai untuk menindaklanjuti laporanmu.',
      'en':
          'Your email and description are used only to follow up your report.',
    },
    'contactSendFailed': {
      'id': 'Laporan gagal dikirim. Coba lagi.',
      'en': 'Failed to send the report. Please try again.',
    },
    'contactNetworkError': {
      'id': 'Tidak ada koneksi. Sambungkan internet lalu coba lagi.',
      'en': 'No connection. Connect to the internet and try again.',
    },
    'historyTitle': {'id': 'Riwayat Scan', 'en': 'Scan History'},
    'filterAll': {'id': 'Semua', 'en': 'All'},
    'noHistory': {
      'id': 'Belum ada riwayat scan.',
      'en': 'No scan history yet.',
    },
    'delete': {'id': 'Hapus', 'en': 'Delete'},
    'cancel': {'id': 'Batal', 'en': 'Cancel'},
    'loadMore': {'id': 'Muat lebih banyak', 'en': 'Load more'},
    'ok': {'id': 'Oke', 'en': 'OK'},
    'close': {'id': 'Tutup', 'en': 'Close'},
    'retry': {'id': 'Coba lagi', 'en': 'Retry'},
    'loading': {'id': 'Memuat...', 'en': 'Loading...'},
    'errorGeneric': {
      'id': 'Terjadi kesalahan. Coba lagi.',
      'en': 'Something went wrong. Please try again.',
    },
    'offline': {'id': 'Offline', 'en': 'Offline'},
    'online': {'id': 'Online', 'en': 'Online'},
    'onlineBanner': {
      'id': 'Kamu sedang online. Data terbaru siap dipakai.',
      'en': 'You are online. Fresh data is ready to use.',
    },
    'offlineBanner': {
      'id': 'Kamu sedang offline. Konten yang tersimpan tetap bisa dibuka; scan AI dan sinkronisasi menunggu koneksi.',
      'en': 'You are offline. Saved content still works; AI scans and sync wait for a connection.',
    },
    'backOnline': {
      'id': 'Kembali online. Data bisa disinkronkan lagi.',
      'en': 'Back online. Data can sync again.',
    },
    'readTime': {'id': '{n} menit baca', 'en': '{n} min read'},
    'readLabel': {'id': 'Baca', 'en': 'Read'},
    'stepsLabel': {'id': '{n} langkah', 'en': '{n} steps'},
    'catOrganik': {'id': 'Organik', 'en': 'Organic'},
    'catGunaUlang': {'id': 'Anorganik Guna Ulang', 'en': 'Reusable Inorganic'},
    'catDaurUlang': {
      'id': 'Anorganik Daur Ulang',
      'en': 'Recyclable Inorganic',
    },
    'catB3': {'id': 'B3', 'en': 'Hazardous (B3)'},
    'catResidu': {'id': 'Residu', 'en': 'Residual'},
    'easy': {'id': 'Mudah', 'en': 'Easy'},
    'medium': {'id': 'Sedang', 'en': 'Medium'},
    'hard': {'id': 'Sulit', 'en': 'Hard'},
    'sourceGemini': {'id': 'Gemini AI', 'en': 'Gemini AI'},
    'sourceMock': {'id': 'Mode Uji', 'en': 'Test Mode'},
    'sourceOffline': {'id': 'Dataset Lokal', 'en': 'Local Dataset'},
    'networkError': {
      'id': 'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      'en': 'Cannot reach the server. Check your internet connection.',
    },
    'quotaExceeded': {
      'id': 'Batas scan AI hari ini tercapai. Gunakan mode offline atau coba lagi besok.',
      'en': 'Today\'s AI scan limit is reached. Use offline mode or try again tomorrow.',
    },
    'invalidCredentials': {
      'id': 'Email atau kata sandi salah.',
      'en': 'Incorrect email or password.',
    },
    'emailExists': {
      'id': 'Email sudah terdaftar.',
      'en': 'This email is already registered.',
    },
    'or': {'id': 'atau', 'en': 'or'},
    'claim': {'id': 'Klaim', 'en': 'Claim'},
    'claimed': {'id': 'Sudah diklaim', 'en': 'Claimed'},
    'scanCount': {'id': 'scan', 'en': 'scans'},
    'streakDays': {'id': 'hari beruntun', 'en': 'day streak'},
    'totalScans': {'id': 'Total scan', 'en': 'Total scans'},
    'environmentalImpact': {
      'id': 'Dampak lingkungan',
      'en': 'Environmental impact',
    },
    'examples': {'id': 'Contoh', 'en': 'Examples'},
    'photoTipsTitle': {'id': 'Tips foto yang baik', 'en': 'Photo tips'},
    'photoTip1': {
      'id': 'Gunakan cahaya alami dan latar yang polos.',
      'en': 'Use natural light and a plain background.',
    },
    'photoTip2': {
      'id': 'Foto satu benda saja agar AI lebih akurat.',
      'en': 'Photograph one item at a time for better accuracy.',
    },
    'photoTip3': {
      'id': 'Pastikan benda terlihat jelas, tidak terpotong.',
      'en': 'Keep the whole item visible and in focus.',
    },
    'imagePickFailed': {
      'id': 'Gagal mengambil gambar. Coba lagi.',
      'en': 'Could not pick an image. Please try again.',
    },
    'back': {'id': 'Kembali', 'en': 'Back'},
    'deleteScanConfirm': {
      'id': 'Hapus scan ini dari riwayat?',
      'en': 'Delete this scan from your history?',
    },
    'scanDeleted': {'id': 'Scan dihapus.', 'en': 'Scan deleted.'},
    'avatarUpdated': {
      'id': 'Foto profil diperbarui.',
      'en': 'Profile photo updated.',
    },
    'removePhoto': {'id': 'Hapus foto', 'en': 'Remove photo'},
    'changePhoto': {'id': 'Ubah foto', 'en': 'Change photo'},
    'openLinkFailed': {
      'id': 'Tautan tidak bisa dibuka.',
      'en': 'Could not open the link.',
    },
    'readMore': {'id': 'Baca selengkapnya', 'en': 'Read more'},
    'challengeProgress': {
      'id': 'Progres tantangan',
      'en': 'Challenge progress',
    },
    'tapToTry': {'id': 'Ketuk untuk mencoba lagi.', 'en': 'Tap to try again.'},
    'levelProgress': {'id': 'Progres level', 'en': 'Level progress'},
    'nextLevel': {'id': 'Level berikutnya', 'en': 'Next level'},
    'maxLevel': {'id': 'Level tertinggi', 'en': 'Max level'},
    'loggingIn': {'id': 'Memproses...', 'en': 'Processing...'},
    'aboutTagline': {
      'id': 'Pilah sampah, mulai dari hal kecil.',
      'en': 'Sort waste, starting with small steps.',
    },
    'madeFor': {
      'id': 'Dibuat untuk gerakan pilah sampah Indonesia.',
      'en': 'Built for Indonesia\'s waste sorting movement.',
    },
    'navHome': {'id': 'Beranda', 'en': 'Home'},
    'navScan': {'id': 'Scan', 'en': 'Scan'},
    'navEducation': {'id': 'Edukasi', 'en': 'Learn'},
    'navSettings': {'id': 'Pengaturan', 'en': 'Settings'},
    'settingsSubtitle': {
      'id': 'Kelola akun dan preferensi aplikasimu.',
      'en': 'Manage your account and app preferences.',
    },
    'preferences': {'id': 'Preferensi', 'en': 'Preferences'},
    'photoSource': {'id': 'Pilih sumber foto', 'en': 'Choose photo source'},
    'camera': {'id': 'Kamera', 'en': 'Camera'},
    'gallery': {'id': 'Galeri', 'en': 'Gallery'},
    'chooseTheme': {'id': 'Pilih tema', 'en': 'Choose theme'},
    'chooseLanguage': {'id': 'Pilih bahasa', 'en': 'Choose language'},
    'systemMode': {'id': 'Ikuti sistem', 'en': 'Follow system'},
    'profilePhoto': {'id': 'Foto profil', 'en': 'Profile photo'},
    'editNameHint': {'id': 'Nama tampilan', 'en': 'Display name'},
    'nameRequired': {
      'id': 'Nama tidak boleh kosong.',
      'en': 'Name cannot be empty.',
    },
    'saveChanges': {'id': 'Simpan perubahan', 'en': 'Save changes'},
    'dangerZone': {'id': 'Zona berbahaya', 'en': 'Danger zone'},
    'appVersionBuild': {'id': 'Versi & build', 'en': 'Version & build'},
    'contentLanguageNote': {
      'id': 'Perubahan bahasa berlaku untuk antarmuka dan konten dari server.',
      'en': 'Language changes apply to the interface and server content.',
    },
    'offlineModelTitle': {
      'id': 'Model offline 12 kelas',
      'en': '12-class offline model',
    },
    'offlineModelDesc': {
      'id': 'Klasifikasi offline memakai pemetaan 12 kelas Kaggle (baterai, biologis, kaca, kardus, pakaian, logam, kertas, plastik, sepatu, residu) ke 5 kategori SIPSN. Model TFLite boleh ditambahkan nanti tanpa mengubah UI.',
      'en': 'Offline classification maps the 12 Kaggle classes (battery, biological, glass, cardboard, clothes, metal, paper, plastic, shoes, trash) to the 5 SIPSN categories. A TFLite model can be added later without changing the UI.',
    },
    'openSourceLicenses': {
      'id': 'Lisensi open source',
      'en': 'Open source licenses',
    },
    'sourcesSubtitle': {
      'id': 'Sumber konten, panduan, dataset, dan lisensi yang dipakai aplikasi. Semua tautan sudah dicek dan aktif.',
      'en': 'Content, guidance, datasets, and licences used by the app. All links are checked and live.',
    },
    'visitSource': {'id': 'Buka sumber', 'en': 'Open source'},
    'aiDisclaimer': {
      'id': 'Hasil deteksi AI dapat mengalami kekeliruan. Periksa kembali jenis, kondisi fisik sampah, serta aturan pemilahan di wilayah Anda.',
      'en': 'AI detection may make mistakes. Please double-check the waste type, physical condition, and local sorting guidelines.',
    },
    'howItWorks': {'id': 'Cara Kerja Aplikasi', 'en': 'How the App Works'},
    'howItWorksSubtitle': {
      'id': 'Delapan langkah singkat dari foto sampah sampai jadi karya.',
      'en': 'Eight quick steps from a waste photo to something you can make.',
    },
    'howStep1Title': {'id': 'Buka aplikasi', 'en': 'Open the app'},
    'howStep1Desc': {
      'id': 'Masuk atau daftar, lalu mulai dari Beranda.',
      'en': 'Sign in or sign up, then start from Home.',
    },
    'howStep2Title': {'id': 'Pilih Scan Sampah', 'en': 'Choose Scan Waste'},
    'howStep2Desc': {
      'id': 'Ketuk menu Scan di navigasi bawah.',
      'en': 'Tap the Scan tab in the bottom navigation.',
    },
    'howStep3Title': {
      'id': 'Ambil atau unggah foto',
      'en': 'Take or upload a photo',
    },
    'howStep3Desc': {
      'id': 'Foto satu benda dengan cahaya cukup dan fokus jelas.',
      'en': 'Photograph one item in good light and sharp focus.',
    },
    'howStep4Title': {
      'id': 'AI mendeteksi jenis sampah',
      'en': 'AI detects the waste type',
    },
    'howStep4Desc': {
      'id': 'Gemini membaca bentuk dan teks pada gambar.',
      'en': 'Gemini reads the shape and text in the image.',
    },
    'howStep5Title': {
      'id': 'Lihat nama dan kategori',
      'en': 'See the name and category',
    },
    'howStep5Desc': {
      'id': 'Hasil menampilkan nama benda, bahan, dan tingkat keyakinan.',
      'en': 'The result shows the item name, material, and confidence.',
    },
    'howStep6Title': {
      'id': 'Dapatkan rekomendasi',
      'en': 'Get recommendations',
    },
    'howStep6Desc': {
      'id': 'Aplikasi menawarkan beberapa ide pengolahan yang aman.',
      'en': 'The app offers several safe ways to handle the waste.',
    },
    'howStep7Title': {
      'id': 'Pilih satu ide daur ulang',
      'en': 'Pick a recycling idea',
    },
    'howStep7Desc': {
      'id': 'Ketuk ide yang paling cocok dengan bahan dan alatmu.',
      'en': 'Tap the idea that best fits your materials and tools.',
    },
    'howStep8Title': {
      'id': 'Ikuti panduan pembuatan',
      'en': 'Follow the build guide',
    },
    'howStep8Desc': {
      'id': 'Lihat alat, bahan, langkah berurutan, dan catatan keselamatan.',
      'en': 'See tools, materials, ordered steps, and safety notes.',
    },
    'bankTitle': {'id': 'Lokasi Bank Sampah', 'en': 'Waste Bank Locations'},
    'bankSubtitle': {
      'id': 'Temukan titik setor terdekat untuk sampah yang sudah dipilah.',
      'en': 'Find the nearest drop-off point for your sorted waste.',
    },
    'bankSearchHint': {
      'id': 'Cari nama, alamat, atau kota',
      'en': 'Search name, address, or city',
    },
    'bankEmpty': {
      'id': 'Belum ada bank sampah yang cocok. Coba kata kunci lain.',
      'en': 'No waste bank matches. Try another keyword.',
    },
    'bankOpenMaps': {'id': 'Buka peta', 'en': 'Open maps'},
    'bankCall': {'id': 'Telepon', 'en': 'Call'},
    'bankVerified': {'id': 'Terverifikasi', 'en': 'Verified'},
    'bankHours': {'id': 'Jam buka', 'en': 'Opening hours'},
    'bankDistance': {'id': '{km} km dari lokasi', 'en': '{km} km away'},
    'bankDataNote': {
      'id': 'Data lokasi berasal dari sumber resmi pemerintah daerah, Satu Data, dan OpenStreetMap. Kondisi dapat berubah, jadi konfirmasi dulu sebelum datang.',
      'en': 'Location data comes from official local-government sources, Satu Data, and OpenStreetMap. Conditions may change, so confirm before visiting.',
    },
    'bankNearMe': {'id': 'Urutkan dari terdekat', 'en': 'Sort by nearest'},
    'bankFilterAll': {'id': 'Semua', 'en': 'All'},
    'bankSearchEmpty': {
      'id': 'Ketik nama bank, kelurahan, atau kota.',
      'en': 'Search a bank name, ward, or city.',
    },
    'bankResultCount': {
      'id': '{n} lokasi ditemukan',
      'en': '{n} locations found',
    },
    'bankNearestHint': {
      'id': 'Aktifkan lokasi untuk mengurutkan dari yang terdekat.',
      'en': 'Turn on location to sort by nearest.',
    },
    'bankSources': {'id': 'Sumber data', 'en': 'Data sources'},
    'bankSourcesNote': {
      'id': 'Data resmi DKI Jakarta (Satu Data + e-Bank DLH), Green DLH Kota Tangerang, dan OpenStreetMap. Titik komunitas ditandai belum terverifikasi.',
      'en': 'Official DKI Jakarta data (Satu Data + DLH e-Bank), Green DLH Tangerang, and OpenStreetMap. Community points are marked unverified.',
    },
    'bankOfficial': {'id': 'Resmi', 'en': 'Official'},
    'bankCommunity': {'id': 'Komunitas', 'en': 'Community'},
    'bankTypeBsu': {'id': 'BSU', 'en': 'BSU'},
    'bankTypeBsi': {'id': 'BSI', 'en': 'BSI'},
    'bankFilterType': {'id': 'Jenis', 'en': 'Type'},
    'bankReport': {'id': 'Laporkan data', 'en': 'Report data'},
    'bankReportTitle': {
      'id': 'Laporkan masalah lokasi',
      'en': 'Report a location issue',
    },
    'bankReportSubtitle': {
      'id': 'Bantu kami menjaga data tetap akurat. Laporan akan diperiksa tim.',
      'en': 'Help us keep the data accurate. Reports are reviewed by the team.',
    },
    'bankReportClosed': {
      'id': 'Sudah tutup / tidak ada',
      'en': 'Closed / not there',
    },
    'bankReportWrongAddress': {'id': 'Alamat salah', 'en': 'Wrong address'},
    'bankReportWrongLocation': {
      'id': 'Titik peta bergeser',
      'en': 'Map pin is off',
    },
    'bankReportDuplicate': {'id': 'Data ganda', 'en': 'Duplicate entry'},
    'bankReportOther': {'id': 'Lainnya', 'en': 'Other'},
    'bankReportNote': {
      'id': 'Catatan tambahan (opsional)',
      'en': 'Additional note (optional)',
    },
    'bankReportSend': {'id': 'Kirim laporan', 'en': 'Send report'},
    'bankReportThanks': {
      'id': 'Terima kasih! Laporanmu sudah diterima.',
      'en': 'Thank you! Your report was received.',
    },
    'bankReportFailed': {
      'id': 'Laporan belum terkirim. Coba lagi.',
      'en': 'Report was not sent. Please try again.',
    },
    'bankUseMyLocation': {'id': 'Gunakan lokasi saya', 'en': 'Use my location'},
    'bankRadius': {'id': 'Radius {km} km', 'en': '{km} km radius'},
    'bankNoResultsNearby': {
      'id': 'Tidak ada bank sampah dalam radius ini. Perbesar radius atau cari manual.',
      'en': 'No waste banks in this radius. Widen it or search manually.',
    },
    'provinceTitle': {'id': 'Dashboard Provinsi', 'en': 'Province Dashboard'},
    'provinceSubtitle': {
      'id': 'Data timbulan dan pengelolaan sampah dari SIPSN.',
      'en': 'Waste generation and management data from SIPSN.',
    },
    'provinceNational': {'id': 'Nasional', 'en': 'National'},
    'provinceTpd': {'id': 'ton/hari', 'en': 'tons/day'},
    'provinceAnnual': {'id': 'ton/tahun', 'en': 'tons/year'},
    'provinceManaged': {'id': 'Sampah terkelola', 'en': 'Managed waste'},
    'provinceBsu': {'id': 'BSU aktif', 'en': 'Active BSU'},
    'provinceBsi': {'id': 'BSI aktif', 'en': 'Active BSI'},
    'provinceCities': {'id': '{n} kab/kota', 'en': '{n} cities/regencies'},
    'provinceShare': {'id': '{pct}% dari nasional', 'en': '{pct}% of national'},
    'provinceCompare': {
      'id': 'Peringkat {rank} dari {total}',
      'en': 'Rank {rank} of {total}',
    },
    'provinceDetail': {
      'id': 'Rincian kab/kota',
      'en': 'City/regency breakdown',
    },
    'provinceSourceNote': {
      'id': 'Sumber: SIPSN Kementerian Lingkungan Hidup, data terverifikasi 2026. Angka tahunan adalah estimasi ton/hari × 365.',
      'en': 'Source: SIPSN, Ministry of Environment, verified 2026 data. Yearly figures are estimates of tons/day × 365.',
    },
    'provinceSearch': {'id': 'Cari provinsi', 'en': 'Search province'},
    'provinceLowData': {
      'id': 'Sebagian daerah belum melaporkan data lengkap.',
      'en': 'Some regions have not reported complete data.',
    },
    'provinceProvinceCount': {'id': 'Provinsi', 'en': 'Provinces'},
    'bankLocationDenied': {
      'id': 'Izin lokasi tidak aktif. Daftar tetap bisa dicari manual.',
      'en':
          'Location permission is off. You can still search the list manually.',
    },
    'bankLocating': {
      'id': 'Mencari lokasi...',
      'en': 'Finding your location...',
    },
    'bankAll': {'id': 'Semua', 'en': 'All'},
    'bankDistanceUnknown': {
      'id': 'Jarak tidak diketahui',
      'en': 'Distance unknown',
    },
    'quizTitle': {'id': 'Kuis Pilah Sampah', 'en': 'Waste Sorting Quiz'},
    'quizSubtitle': {
      'id': 'Uji pemahamanmu, lalu dengarkan penjelasannya.',
      'en': 'Test your knowledge, then listen to the explanation.',
    },
    'quizCardDesc': {
      'id': '5 pertanyaan singkat tentang memilah sampah.',
      'en': '5 quick questions about sorting waste.',
    },
    'startQuiz': {'id': 'Mulai kuis', 'en': 'Start quiz'},
    'questionOf': {
      'id': 'Pertanyaan {n} dari {total}',
      'en': 'Question {n} of {total}',
    },
    'quizCorrect': {'id': 'Benar!', 'en': 'Correct!'},
    'quizWrong': {'id': 'Belum tepat', 'en': 'Not quite'},
    'quizExplanation': {'id': 'Penjelasan', 'en': 'Explanation'},
    'nextQuestion': {'id': 'Pertanyaan berikutnya', 'en': 'Next question'},
    'seeResult': {'id': 'Lihat hasil', 'en': 'See result'},
    'quizResultTitle': {'id': 'Hasil kuis', 'en': 'Quiz result'},
    'quizScoreText': {
      'id': '{score} dari {total} jawaban benar',
      'en': '{score} of {total} correct',
    },
    'quizBest': {'id': 'Skor terbaik: {score}', 'en': 'Best score: {score}'},
    'playAgain': {'id': 'Main lagi', 'en': 'Play again'},
    'listenAloud': {'id': 'Dengarkan', 'en': 'Listen'},
    'quizPerfect': {
      'id': 'Sempurna! Kamu sudah paham dasar pemilahan.',
      'en': 'Perfect! You know the sorting basics.',
    },
    'quizGood': {
      'id': 'Bagus! Ulangi sekali lagi agar makin yakin.',
      'en': 'Good job! One more round to be sure.',
    },
    'quizTryAgain': {
      'id': 'Terus belajar. Baca Panduan Pilah lalu coba lagi.',
      'en': 'Keep learning. Read the Sorting Guide and try again.',
    },
    'queueTitle': {
      'id': 'Scan menunggu koneksi',
      'en': 'Scans waiting for connection',
    },
    'queuePending': {
      'id': '{n} scan tersimpan di perangkat dan akan dikirim otomatis.',
      'en': '{n} scans saved on this device and will be sent automatically.',
    },
    'queueSaved': {
      'id': 'Scan disimpan. Hasil AI akan dikirim saat koneksi kembali.',
      'en':
          'Scan saved. The AI result will be sent when the connection returns.',
    },
    'queueSynced': {
      'id': '{n} scan offline berhasil disinkronkan.',
      'en': '{n} offline scans synced.',
    },
    'queueSyncFailed': {
      'id': 'Sinkronisasi belum berhasil. Data tetap tersimpan.',
      'en': 'Sync did not finish. Your scans are still saved.',
    },
    'syncNow': {'id': 'Kirim sekarang', 'en': 'Send now'},
    'queueSending': {'id': 'Mengirim...', 'en': 'Sending...'},
    'barcodeTitle': {
      'id': 'Scan Barcode Kemasan',
      'en': 'Packaging Barcode Scan',
    },
    'barcodeShort': {'id': 'Scan Barcode', 'en': 'Barcode Scan'},
    'barcodeSubtitle': {
      'id': 'Arahkan kamera ke barcode. Data produk dibaca dari Open Food Facts, lalu dipetakan ke kategori sampah.',
      'en': 'Point the camera at a barcode. Product data is read from Open Food Facts and mapped to a waste category.',
    },
    'barcodeScanHint': {
      'id': 'Posisikan barcode di dalam kotak',
      'en': 'Place the barcode inside the frame',
    },
    'barcodeManual': {'id': 'Ketik kode manual', 'en': 'Enter code manually'},
    'barcodeInputHint': {
      'id': 'Contoh: 8992761111002',
      'en': 'Example: 8992761111002',
    },
    'barcodeSearch': {'id': 'Cari produk', 'en': 'Look up product'},
    'barcodeInvalid': {
      'id': 'Kode harus 8-14 angka.',
      'en': 'The code must be 8-14 digits.',
    },
    'barcodeNotFound': {
      'id':
          'Produk belum ada di database. Tetap pilah kemasannya secara manual.',
      'en': 'Product is not in the database yet. Sort the packaging manually.',
    },
    'barcodeProduct': {'id': 'Produk', 'en': 'Product'},
    'barcodeBrand': {'id': 'Merek', 'en': 'Brand'},
    'barcodeQuantity': {'id': 'Isi', 'en': 'Quantity'},
    'barcodePackaging': {'id': 'Kemasan', 'en': 'Packaging'},
    'barcodeSuggestion': {'id': 'Saran pemilahan', 'en': 'Sorting suggestion'},
    'barcodeSourceNote': {
      'id': 'Data produk berasal dari Open Food Facts (Open Database License). Kategori sampah adalah perkiraan otomatis dari jenis kemasan; periksa kondisi fisiknya.',
      'en': 'Product data comes from Open Food Facts (Open Database License). The waste category is an automatic estimate from the packaging type; check the physical item.',
    },
    'barcodeScanAgain': {'id': 'Scan lagi', 'en': 'Scan again'},
    'barcodeNoCamera': {
      'id': 'Kamera tidak tersedia. Gunakan input kode manual.',
      'en': 'Camera is unavailable. Use manual code entry.',
    },
    'barcodeTorch': {'id': 'Senter', 'en': 'Torch'},
    'barcodeFindBank': {'id': 'Cari bank sampah', 'en': 'Find a waste bank'},
    'barcodeAiNote': {
      'id': 'Kategori ini saran otomatis, bukan hasil scan AI visual. Cocokkan dengan label dan kondisi kemasan.',
      'en': 'This category is an automatic suggestion, not a visual AI scan. Match it with the label and packaging condition.',
    },
  };
}

class _L10nDelegate extends LocalizationsDelegate<L10n> {
  const _L10nDelegate();

  @override
  bool isSupported(Locale locale) => ['id', 'en'].contains(locale.languageCode);

  @override
  Future<L10n> load(Locale locale) {
    return SynchronousFuture(L10n(locale.languageCode == 'en' ? 'en' : 'id'));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<L10n> old) => false;
}
