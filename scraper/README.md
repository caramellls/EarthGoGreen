# Scraper SIPSN

Script ini mengambil snapshot publik dari dashboard SIPSN dan menyimpannya
sebagai data yang dibundel aplikasi.

## Menjalankan

Dari root repo:

```powershell
python scraper/scrape_sipsn.py
```

Tidak perlu dependency tambahan; script memakai standard library Python 3.11+.

## Yang diambil

- Urutan alamat: `https://sampahnasional.kemenlh.go.id/` (baru), lalu
  `https://sipsn.menlhk.go.id/` (lama) jika alamat baru gagal.
- KPI nasional: jumlah penduduk, jumlah TPA, kab/kota terverifikasi, dan
  progress sanksi administrasi.
- Tabel detail kabupaten/kota: provinsi, kota/kabupaten, timbulan (`data-order`),
  dan `% S. Terkelola`.

## Penyaringan

Hanya baris yang memiliki provinsi, nama kabupaten/kota, timbulan numerik, dan
persentase terkelola yang dipakai. Baris kosong di tabel situs diabaikan.
Angka nasional dan provinsi dihitung dari baris yang lolos filter, bukan dari
kartu KPI situs yang dibulatkan. Karena itu hasil bisa berbeda tipis dari angka
yang tampil di dashboard.

## Output

- `content/national_waste_data.json` — sumber kanonik.
- `app/assets/content/national_waste_data.json` — salinan yang dibundel Flutter.

Jalankan ulang script ini untuk memperbarui snapshot, lalu build ulang aplikasi.
Data SIPSN berasal dari pelaporan daerah, bukan survei independen. Gunakan untuk
tren dan proporsi, bukan sebagai angka mutlak.
