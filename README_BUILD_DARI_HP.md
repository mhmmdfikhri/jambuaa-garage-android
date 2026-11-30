JAMBUAA GARAGE V11 — Android Cloud Build
========================================

Paket ini disiapkan agar APK DEBUG dapat dibangun di GitHub Actions,
jadi pengguna bisa melakukan proses dari HP tanpa memasang Android Studio.

Yang disediakan:
- Sumber aplikasi V11 di folder www/
- Capacitor 7 dan konfigurasi Android
- Workflow GitHub Actions: .github/workflows/build-android.yml

Cara membangun hanya dengan HP:
1. Buat akun / masuk ke GitHub melalui browser HP: https://github.com
2. Buat repository baru bernama jambuaa-garage-android.
   Untuk menjaga source lebih privat, pilih Private.
3. Ekstrak ZIP ini di HP menggunakan aplikasi pengelola arsip.
4. Upload seluruh ISI folder hasil ekstrak ke repository GitHub
   (termasuk folder tersembunyi .github/workflows).
   Jika situs mobile menyulitkan upload folder, aktifkan "Situs desktop"
   di menu browser. Pastikan file build-android.yml berada tepat di:
   .github/workflows/build-android.yml
5. Setelah upload selesai, buka tab Actions di repository.
6. Pilih "Build JAMBUAA GARAGE Android APK", lalu tekan "Run workflow"
   jika workflow belum berjalan otomatis.
7. Tunggu proses selesai dengan tanda hijau.
8. Buka hasil run, cari bagian Artifacts, lalu unduh
   jambuaa-garage-debug-apk. Ekstrak ZIP artifact dan ambil app-debug.apk.
9. Buka APK di HP untuk memasang. Android mungkin meminta izin
   "Install unknown apps" untuk browser/file manager yang digunakan.

PENTING:
- Ini menghasilkan APK DEBUG untuk uji coba, bukan APK release bertanda tangan
  untuk distribusi publik/Play Store.
- APK belum dibangun atau diuji di perangkat fisik.
- Untuk koneksi Supabase dan transaksi, HP tetap memerlukan internet.
- Pastikan SQL tambahan V10 dan V11 sudah diterapkan pada project Supabase
  yang benar dan kebijakan RLS sesuai.
- Jangan unggah source ke repository publik jika file konfigurasi berisi
  kunci rahasia. Periksa www/index.html sebelum upload.
- Jangan mengirimkan password, service-role key, atau kredensial Supabase
  melalui chat. Kunci service-role tidak boleh ditanam di aplikasi klien.

Jika build gagal:
- Buka run Actions yang merah, lihat bagian log yang gagal.
- Jangan bagikan token atau rahasia GitHub saat meminta bantuan.


PEMBARUAN CETAK & NOTA ANDROID
------------------------------
Build ini menambahkan plugin Capacitor untuk:
- Membuka dialog cetak Android (PrintManager).
- Menyimpan PNG nota ke Dokumen/JAMBUAA GARAGE di ruang penyimpanan aplikasi.
- Membagikan file PNG melalui menu berbagi Android (termasuk WhatsApp).

Setelah perubahan diunggah ke repository, jalankan workflow GitHub Actions
kembali dan pasang APK hasil build terbaru. Fitur printer tetap bergantung
pada layanan cetak Android/printer yang terpasang di perangkat.
