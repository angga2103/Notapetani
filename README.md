# Nota Petani (v2.0 - Flutter Android)

Aplikasi kasir & pencatatan nota hasil bumi **100% offline** untuk lapak dan pengepul hasil tani.

## Fitur Utama
- **Buat Nota & Timbangan Berulang**: Input komoditas dengan satuan bebas (`Kg`, `Bj`, `Ikat`, `Karung`, atau ketik bebas), autocomplete petani (auto-isi nomor WA) & barang (ingat satuan & harga terakhir), serta input timbangan berulang yang praktis (klik `+ Timbang` atau ketik `..`).
- **Pratinjau & Cetak Thermal 58mm**: Format struk 32 karakter dengan pengelompokan otomatis item sejenis + `Keterangan item`, cetak langsung ke printer Bluetooth Thermal 58mm, salin teks, atau kirim via WhatsApp.
- **Rekap & Analisis**: Dashboard omzet total, jumlah transaksi hari ini, petani terbaik bulan ini, grafik omzet 7 hari terakhir, filter petani/tanggal/barang, Ringkasan Harian Admin, dan ekspor CSV (Excel).
- **Backup & Restore JSON**: Mendukung backup/restore data transaksi (termasuk impor file backup dari versi Web PWA `nota58_petani`).
- **Info Developer & Donasi**: Halaman informasi developer dan dukungan sukarela.

## Build & Release
APK dirilis otomatis melalui GitHub Actions (`.github/workflows/release-apk.yml`) dengan Android Release Keystore yang tersimpan di GitHub Secrets.
