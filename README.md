# EarthGoGreen

EarthGoGreen adalah aplikasi Android (Flutter) dengan backend REST API (FastAPI) untuk
mengenali jenis sampah dari foto, memandu pemilahan sesuai 5 kategori SIPSN/KLHK, dan
memberi ide pemanfaatan ulang. Antarmuka tersedia dalam Bahasa Indonesia dan Inggris,
dengan tema terang hijau-putih dan mode gelap.

**Rilis terbaru: 1.6.2 (versionCode 11) — 17 Desember 2026.** APK didistribusikan
langsung (sideload), bukan lewat Play Store. Backend produksi berjalan di VPS dan
hanya diakses lewat Cloudflare Tunnel.

## Status Rilis

| Item | Nilai |
|---|---|
| Versi | `1.6.2` (versionCode `11`) |
| Terakhir diperbarui | 17 Desember 2026 |
| Tanggal rilis | 17 Desember 2026 |
| APK utama | `dist/EarthGoGreen-1.6.2.apk` |
| Ukuran APK | 74.940.823 byte |
| SHA-256 APK | `69112AF3B3E441DA0EEBA4976176FE8934E2CADB42A2798CBEA0BDDF4C6E74F8` |
| AAB cadangan | `dist/EarthGoGreen-1.6.2.aab` (66.876.729 byte) |
| SHA-256 AAB | `BB7A416267ED10B621E9141C0024E3A1328D2BCBD77E25E6ACD864FC730E9BF0` |
| Package | `com.earthgogreen.earthgogreen` |
| Minimum Android | Android 7.0 (API 24) |
| Tanda tangan | keystore rilis, SHA-1 `EA:C3:1E:00:14:C8:16:8D:39:E6:90:95:3E:04:50:3E:85:08:BE:93` |
| API publik | `https://walks-rochester-adam-andrews.trycloudflare.com` |

Detail perubahan, hash, dan checklist rilis ada di `docs/release-notes-1.6.2.md`,
`docs/release.md`, dan `docs/security.md`.

## APK Ini Apa?

`dist/EarthGoGreen-1.6.2.apk` adalah **APK release bertanda tangan** untuk perangkat
Android. APK adalah klien yang memanggil API EarthGoGreen; backend tidak ikut masuk ke
dalam APK.

- APK memakai **HTTPS** ke URL tunnel yang ditanam saat build (`API_BASE_URL`).
- Login Google memakai **Web application OAuth client** sebagai audience token, dengan
  OAuth client Android yang memverifikasi package + SHA-1 rilis.
- Data akun, riwayat scan, dan foto disimpan di server, bukan di dalam APK.
- APK bisa dipasang ulang untuk menimpa versi lama selama ditandatangani keystore rilis
  yang sama dan `versionCode` naik.

Kalau **hanya backend** yang berubah, APK tidak perlu dibangun ulang. Kalau **kode
Flutter/UI** berubah atau **URL tunnel berubah**, APK harus dibangun ulang dan dikirim
ke pengguna.

APK meminta izin seminimal mungkin: **Kamera**, **Lokasi saat dipakai**
(`ACCESS_FINE_LOCATION` + `ACCESS_COARSE_LOCATION`), **Internet**, dan
`ACCESS_NETWORK_STATE` (kebutuhan ML Kit barcode offline). Izin biometrik/fingerprint
bawaan library sudah dikeluarkan dari APK. Tidak ada izin lokasi latar belakang, penyimpanan,
kontak, atau notifikasi. Rincian ada di **Pengaturan → Keamanan & Izin** di aplikasi.

> **Play Protect & sideload:** aplikasi di luar Play Store bisa memunculkan peringatan
> standar Android/Play Protect ("aplikasi tidak dikenal") walaupun APK bersih dan
> bertanda tangan rilis. Itu tidak bisa dihapus total lewat kode. Cocokkan SHA-256 APK
> dengan pesan pengiriman sebelum memasang; peringatan jenis ini hanya hilang sepenuhnya
> bila dipasang lewat Play Store atau distribusi terkelola.

## Arsitektur: APK ↔ Cloudflare ↔ VPS

```
HP Android
  APK EarthGoGreen
        │ HTTPS
        ▼
Cloudflare edge (trycloudflare.com)
        │ QUIC tunnel
        ▼
VPS / container  (/opt/earthgogreen)
  cloudflared  ──HTTP──►  127.0.0.1:8000
                            Uvicorn + FastAPI
                              ├── SQLite  /data/earthgogreen.db
                              ├── upload  /data/uploads
                              ├── avatar  /data/avatars
                              ├── bantuan /data/help/*.txt
                              ├── Gemini API (analisis foto)
                              └── Open Food Facts (barcode)
```

Port API **tidak dibuka langsung ke internet**. Semua trafik publik masuk lewat
Cloudflare Tunnel, lalu `cloudflared` meneruskannya ke Uvicorn di dalam server. VPS hanya
menjalankan API; APK selalu dibangun di PC pengembangan.

### Alur request utama

| Aksi di APK | Endpoint | Yang terjadi |
|---|---|---|
| Daftar / masuk | `POST /api/v1/auth/register`, `/login`, `/google` | Akun dibuat/diverifikasi, access token + refresh token diterbitkan. |
| Scan sampah | `POST /api/v1/scans/analyze` | Foto divalidasi dan di-re-encode, dikirim ke Gemini, hasil multi-objek/OCR disimpan bersama foto. |
| Riwayat scan | `GET /api/v1/scans`, `GET /api/v1/scans/{id}` | Mengambil hasil dan foto milik akun yang login. |
| Barcode | `GET /api/v1/barcodes/{code}` | Lookup Open Food Facts lewat server, lalu saran kategori sampah. |
| Bank sampah | `GET /api/v1/bank-sampah`, `/sources`, laporan | Daftar titik, jarak, status verifikasi, dan laporan koreksi. |
| Provinsi / edukasi | `GET /api/v1/provinces`, `/education`, `/tutorials` | Data SIPSN dan konten bilingual. |
| Bantuan & Kontak | `POST /api/v1/support` | Laporan disimpan sebagai `.txt` di `/data/help`; rate limit 5/menit per IP. |
| Kebijakan privasi | `GET /privacy` | HTML 15 bagian dari `content/privacy_policy.html`. |
| Health check | `GET /api/v1/healthz` | `{"status":"ok"}` untuk memastikan API hidup. |

Endpoint selain health, privasi, dan support memerlukan header
`Authorization: Bearer <access_token>`. Refresh token dirotasi dan disimpan sebagai hash
di server.

## Struktur Proyek

```
app/                  Flutter app (Android, iOS, web)
  lib/core/           API client, state, model, l10n, tema, konten offline
  lib/screens/        Auth, shell, home, scan, education, settings, support, security, detail
  lib/widgets/        Komponen bersama (AppScope, kartu, badge, avatar, state)
  assets/content/     Salinan konten JSON offline
  assets/images/      Logo aplikasi (ic_launcher.png)
  test/               Widget test, formulir Kontak, layar Keamanan & Izin
server/               FastAPI + SQLAlchemy async + SQLite (dev)
  app/api/v1/         auth, users, scans, content, gamification, bank, provinces,
                      barcodes, support, health
  app/services/       Gemini/mock, poin, tantangan, penyimpanan file, bank sync
  app/db/             seed konten bilingual dan snapshot bank sampah
  tests/              pytest (keamanan, multi-objek, kontak)
content/              Sumber kanonik konten bilingual + privacy_policy.html
res/                  Sumber logo Android (legacy + adaptive icon)
deploy/vps/           Skrip operasional VPS (watchdog, backup, restore, status)
scripts/              Build + audit APK, deploy VPS, data pipeline, security check
dist/                 APK/AAB rilis
docs/                 Panduan deploy, rilis, keamanan, data, dan distribusi
scraper/              Scraper SIPSN
data/raw/             Dataset mentah (gitignored, dapat diunduh ulang)
backups/              Salinan backup VPS (gitignored)
```

## Menjalankan Backend Lokal

Prasyarat: Python 3.11+.

```powershell
cd server
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -e ".[dev]"
Copy-Item .env.example .env
.\.venv\Scripts\python.exe -m uvicorn app.main:app --host 127.0.0.1 --port 8000
```

- API docs: <http://127.0.0.1:8000/docs>
- Health: `GET /api/v1/healthz`
- Database dev: SQLite `server/earthgogreen.db` (dibuat otomatis).
- Seed berjalan saat startup: 5 kategori, artikel, tutorial, tantangan, dan snapshot bank
  sampah. **Tidak ada akun demo** — daftar dari aplikasi atau lewat
  `POST /api/v1/auth/register`.
- Folder lokal untuk file: `UPLOAD_DIR`, `AVATAR_DIR`, dan `HELP_DIR` (opsional; default
  di bawah `server/data/`).

### Membuat akun

Daftar dari aplikasi (email + kata sandi minimal 8 karakter) atau lewat API:

```powershell
curl.exe -H "Content-Type: application/json" `
  -d '{\"name\":\"Nama Kamu\",\"email\":\"kamu@example.com\",\"password\":\"kata-sandi-ku\"}' `
  http://127.0.0.1:8000/api/v1/auth/register
```

Tanpa `GEMINI_API_KEY`, analisis memakai mesin mock deterministik dan hasilnya ditandai
`source: "mock"`. Isi kunci Gemini di `server/.env` untuk memakai model asli:

```powershell
.\scripts\set_gemini_key.ps1
# opsional, pilih model lain:
.\scripts\set_gemini_key.ps1 -Model gemini-3.5-flash
```

Model default `gemini-3.5-flash-lite` dipilih agar cepat. Gunakan `gemini-3.5-flash` bila
butuh penalaran lebih dalam (lebih lambat).

### Login Google

Google hanya menerbitkan ID token kalau aplikasi memakai **Web application** OAuth client
sebagai server client ID. Client tipe Android tetap wajib untuk verifikasi aplikasi
(package + SHA-1), tetapi bukan untuk audience token.

1. Google Cloud Console → Credentials:
   - **Android client**: package `com.earthgogreen.earthgogreen`, SHA-1 keystore yang
     dipakai build (rilis: `EA:C3:1E:00:14:C8:16:8D:39:E6:90:95:3E:04:50:3E:85:08:BE:93`).
   - **Web application client**: salin Client ID-nya.
2. Isi `server/.env`:
   ```env
   GOOGLE_CLIENT_IDS=<web-client-id>.apps.googleusercontent.com
   ```
3. Build APK dengan server client ID yang sama:
   ```powershell
   .\scripts\build_apk.ps1 -GoogleServerClientId "<web-client-id>.apps.googleusercontent.com"
   ```

Alur di aplikasi: akun yang sudah ada langsung masuk lewat `/api/v1/auth/google`. Akun
baru mendapat formulir Nama (terisi dari Google), Email (terkunci, terverifikasi Google),
Kata sandi baru, dan Ulangi kata sandi, lalu akun dibuat lewat
`/api/v1/auth/google/complete`. Panduan lengkap: `docs/google-signin.md`.

### PostgreSQL (opsional)

```env
DATABASE_URL=postgresql+asyncpg://user:password@localhost:5432/earthgogreen
```

Pasang extra `postgres`: `pip install -e ".[postgres]"`.

## Menjalankan Flutter

Prasyarat: Flutter 3.35+ (Dart 3.13).

```powershell
cd app
flutter pub get
flutter run -d windows     # atau chrome / emulator Android
```

Base URL default:

- Web/desktop: `http://127.0.0.1:8000`
- Android emulator: `http://10.0.2.2:8000`

Ganti dengan:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000
```

Build debug untuk HP di Wi-Fi yang sama memakai cleartext HTTP (hanya untuk development).
APK **release** memakai HTTPS dan `usesCleartextTraffic=false`.

Jika proxy mengganggu dependency:

```powershell
$env:HTTP_PROXY=''; $env:HTTPS_PROXY=''; $env:NO_PROXY='*'
```

## Build APK di PC Sendiri

Semua build APK dilakukan di PC pengembangan, **bukan di VPS**. Skrip default memakai URL
tunnel produksi dan Web OAuth client proyek ini.

```powershell
.\scripts\build_apk.ps1
```

Hasil build:

```text
app/build/app/outputs/flutter-apk/app-release.apk
```

Skrip build menjalankan audit keamanan (`scripts/audit_apk.py`) sebelum menyalin APK ke
`dist/EarthGoGreen-<versi>.apk`. Build dibatalkan bila audit gagal (izin berlebih,
komponen exported tanpa perlindungan, signature bukan rilis, atau ada rahasia di dalam
APK). Audit bisa dijalankan ulang manual:

```powershell
server\.venv\Scripts\python.exe scripts\audit_apk.py dist\EarthGoGreen-1.6.2.apk
(Get-FileHash dist\EarthGoGreen-1.6.2.apk -Algorithm SHA256).Hash
```

Jika URL tunnel berubah, build ulang dengan URL baru:

```powershell
.\scripts\build_apk.ps1 -ApiBaseUrl https://<url-dari-public-url.txt>
```

AAB opsional untuk Play Console/internal testing:

```powershell
cd app
flutter build appbundle --release `
  --dart-define="API_BASE_URL=https://walks-rochester-adam-andrews.trycloudflare.com" `
  --dart-define="GOOGLE_SERVER_CLIENT_ID=295525966709-qcfcu0v4h59rass9eptdapl3g9s8ah6g.apps.googleusercontent.com"
```

Naikkan `version:` di `app/pubspec.yaml` setiap rilis (mis. `1.6.1+10` → `1.6.2+11`).
Build rilis wajib memiliki `app/android/key.properties` dan keystore rilis; Gradle akan
menolak build release bila keduanya tidak ada. Prosedur signing, distribusi, dan checklist
QA: `docs/release.md`.

## Update VPS (Backend/API)

VPS hanya menjalankan API. Update backend **tidak** mengubah APK yang sudah terpasang.
Gunakan skrip deploy dari PC pengembangan (butuh `paramiko`):

```powershell
$env:VPS_HOST = "<host-vps>"
$env:VPS_PORT = "<port-ssh>"
$env:VPS_PASSWORD = "password-ssh"
server\.venv\Scripts\python.exe scripts\deploy_vps.py
```

Yang dilakukan `scripts/deploy_vps.py`:

1. Menjalankan `backup.sh` di server terlebih dahulu.
2. Memaket `server/` + `content/` (tanpa `.env`, database, upload, avatar, cache).
3. Meng-upload lewat SSH dan mengekstrak ke `/opt/earthgogreen`.
4. Menambahkan `HELP_DIR=/data/help` ke `.env` bila belum ada.
5. `pip install .` lalu me-restart API dan watchdog.
6. Proses `cloudflared` tidak dimatikan, jadi URL tunnel tetap selama tunnel hidup.

Data yang tidak ikut tertimpa: `server/.env`, `/data/earthgogreen.db`, `/data/uploads`,
`/data/avatars`, `/data/help`, dan `/data/backups`.

Verifikasi setelah deploy:

```powershell
curl.exe https://walks-rochester-adam-andrews.trycloudflare.com/api/v1/healthz
```

Cek status dan URL tunnel dari server:

```bash
/opt/earthgogreen/status.sh
cat /opt/earthgogreen/public-url.txt
tail -n 50 /var/log/earthgogreen.log
```

Panduan lengkap, deploy manual, dan batasan URL: `docs/deploy-vps.md`.

### Kapan APK harus dibangun ulang?

| Perubahan | Perlu rebuild APK? |
|---|---|
| Kode backend, endpoint, data, teks privacy | Tidak |
| Bug fix Flutter/UI, teks aplikasi, logo | Ya |
| `API_BASE_URL` / URL tunnel berubah | Ya |
| Ganti keystore rilis | Ya, dan daftarkan SHA-1 baru di Google Cloud |

Quick tunnel `trycloudflare.com` bisa berubah saat container atau tunnel restart. Setelah
itu, baca `public-url.txt`, build ulang APK dengan URL baru, lalu kirim APK baru. Untuk URL
permanen, gunakan Cloudflare Named Tunnel dengan domain sendiri.

## Backup, Restore, dan Status

- Backup otomatis tiap **6 jam** ke `/data/backups/earthgogreen-<UTC>.tar.gz` + `.sha256`,
  retensi 14 hari.
- Isi backup: snapshot SQLite, `uploads/`, `avatars/`, `help/`, dan `server/.env`.
- Backup juga dijalankan sebelum `deploy_vps.py` menimpa kode.
- Unduh salinan ke laptop:

  ```powershell
  $env:VPS_HOST = "<host-vps>"
  $env:VPS_PORT = "<port-ssh>"
  $env:VPS_PASSWORD = "..."
  server\.venv\Scripts\python.exe scripts\backup_vps.py list
  server\.venv\Scripts\python.exe scripts\backup_vps.py pull
  ```

- Restore (manual, API berhenti sementara):

  ```bash
  /opt/earthgogreen/restore.sh /data/backups/earthgogreen-YYYYmmdd-HHMMSS.tar.gz
  # tambahkan --with-media untuk upload + avatar + help
  ```

Database lama disimpan sebagai `earthgogreen.db.sebelum-restore-<cap>`.

## Keamanan & Rilis

- Tidak ada akun demo. Akun dibuat lewat register atau Google.
- Rate limit per IP: login/Google 10/menit, register 6/menit, scan 12/menit, barcode
  30/menit, support 5/menit, API umum 240/menit; balasan `429` + `Retry-After`.
- CORS eksplisit, security headers, `/docs` mati di produksi, token di Android Keystore,
  HTTPS wajib, `allowBackup=false`, `dataExtractionRules` mengecualikan seluruh data dari
  backup/transfer, dan `network_security_config` menolak HTTP polos di rilis.
- Izin berlebih (`USE_BIOMETRIC`, `USE_FINGERPRINT`) sudah dikeluarkan lewat manifest
  merger; layar **Pengaturan → Keamanan & Izin** menjelaskan setiap izin dan perlindungan
  data dalam dua bahasa.
- APK rilis ditandatangani keystore rilis (bukan debug) dan build release menolak fallback
  ke debug keystore. Jangan pernah kehilangan `app/android/keystore/` dan
  `app/android/key.properties`.
- Setiap build APK diaudit otomatis oleh `scripts/audit_apk.py` (21 pemeriksaan:
  manifest, izin, komponen exported, jaringan/backup, signature v2, sertifikat, isi APK).
- Kebijakan privasi publik: `/privacy` (sumber `content/privacy_policy.html`, 15 bagian).
- Materi distribusi, deskripsi bilingual, dan daftar screenshot: `docs/store-listing.md`.
- Audit keamanan dan checklist pentest: `docs/security.md`.

## Pengujian

Backend:

```powershell
cd server
.\.venv\Scripts\python.exe -m ruff check app tests
.\.venv\Scripts\python.exe -m pytest tests -q
```

Flutter:

```powershell
cd app
flutter analyze
flutter test
```

Status terakhir: `pytest` 20/20, `ruff` bersih, `flutter analyze` bersih, `flutter test`
13/13, dan audit APK rilis 21/21 lulus. Uji live API juga tersedia lewat:

```powershell
server\.venv\Scripts\python.exe scripts\security_check.py `
  https://walks-rochester-adam-andrews.trycloudflare.com
```

## Konten & Dataset

- Kategori sampah mengikuti **KLHK/SIPSN**: Organik, Anorganik Guna Ulang, Anorganik Daur
  Ulang, B3, Residu.
- Panduan dan tips diringkas dari sumber publik KLHK/SIPSN, Bank Sampah, dan Waste4Change.
  Atribusi tampil di **Pengaturan → Sumber data**.
- Pemetaan offline memakai **Kaggle Garbage Classification (12 kelas)**. Model TFLite belum
  dibundel; lapisan offline memakai pemetaan label + tips lokal.

### Data Bank Sampah

Lokasi bank sampah digabung dari sumber yang benar-benar mempublikasikan data:

- **Satu Data Jakarta** (`data.go.id`) — registri resmi bank sampah DKI Jakarta.
- **e-Bank Sampah DLH DKI Jakarta** — titik peta resmi dengan koordinat.
- **Green DLH Kota Tangerang** — layer ArcGIS bank sampah Kota Tangerang.
- **OpenStreetMap (Overpass)** — titik komunitas, ditandai belum terverifikasi.

Tidak ada titik yang dikarang untuk daerah yang belum punya sumber resmi. Data mentah
disimpan di `data/raw` (gitignored) dan diolah ulang tanpa jaringan:

```powershell
.\scripts\refresh_data.ps1                 # unduh + olah + terapkan
.\scripts\refresh_data.ps1 -SkipFetch      # olah dari file mentah yang ada
.\scripts\refresh_data.ps1 -SkipApply      # olah saja, DB tidak disentuh
```

Tahapan:

1. `scripts/fetch_raw_data.py` — unduh CSV Satu Data, JSON e-Bank, ArcGIS Tangerang,
   Overpass OSM, dan ekspor SIPSN ke `data/raw/` + `manifest.json` (URL, ukuran, SHA-256).
2. `scripts/build_bank_snapshot.py` — filter status aktif, dedupe, gabungkan koordinat,
   dan dedupe lintas sumber radius 250 m.
3. `scripts/build_province_data.py` — agregasi kab/kota SIPSN menjadi 38 provinsi.
4. `scripts/apply_snapshot.py` — terapkan snapshot ke database.

Snapshot tersimpan di `server/app/data/bank_sampah_snapshot.json` dan dipakai untuk seed
instalasi baru. Sinkronisasi live tersedia lewat `scripts/sync_banks.py`. Endpoint
`GET /api/v1/bank-sampah/sources` menampilkan jumlah dan status sumber; laporan koreksi
dikirim lewat `POST /api/v1/bank-sampah/{id}/report`.

Angka per 14 Desember 2026: 9.391 baris registri (4.107 aktif), 2.407 titik e-Bank, 68
titik Tangerang, 44 elemen OSM, dan 510 baris kab/kota SIPSN. Hasil olahan: 4.715 lokasi
bank sampah dan 38 provinsi. Detail: `docs/data-pipeline.md`.

### Data & Sumber di Halaman Edukasi

Halaman **Edukasi → Data & Sumber** menampilkan ringkasan nasional dan referensi yang
dipakai aplikasi: Buku Statistik KLH/BPLH 2024, SIPSN, BPS, Adipura 2025, kajian DPR,
World Bank *What a Waste 3.0*, UNEP *Global Waste Management Outlook 2024*, dan usulan
label pemilahan Uni Eropa (JRC). Snapshot SIPSN diperbarui manual:

```powershell
python scraper/scrape_sipsn.py
```

SIPSN berasal dari pelaporan daerah, bukan survei independen. Gunakan untuk tren dan
proporsi, bukan angka mutlak. Daftar lengkap: `docs/data-sources.md` dan
`content/reference_sources.json`.

## Keterbatasan Saat Ini

- Model TFLite terlatih belum tersedia; klasifikasi offline memakai pemetaan kelas.
- URL quick tunnel Cloudflare dapat berubah saat container/tunnel restart; APK harus
  dibangun ulang bila URL berubah.
- Screenshot Android belum disertakan; ambil dari perangkat sesuai daftar di
  `docs/store-listing.md`.
- Login Google di APK rilis memerlukan SHA-1 rilis yang terdaftar di OAuth client Android.
- Rotasi kredensial yang pernah terekspos (password SSH, Gemini API key, Google client
  secret) masih perlu dilakukan pemilik.

## Lisensi & Atribusi

Kode aplikasi dibuat untuk proyek EarthGoGreen. Font **Plus Jakarta Sans** memakai SIL Open
Font License. Sumber konten pihak ketiga dicantumkan di aplikasi dan `content/sources.json`.
Periksa lisensi dataset Kaggle sebelum mendistribusikan model.
