JAMBUAA GARAGE — Paket sumber Android (V11)
=============================================

Paket ini membungkus aplikasi web V11 yang disediakan menjadi proyek Android
berbasis Capacitor. File aplikasi ditempatkan secara lokal di folder www,
jadi aplikasi tidak bergantung pada akses ke halaman Netlify untuk membuka UI.
Koneksi data tetap menggunakan Supabase yang sudah dikonfigurasi di index.html.

PENTING
-------
- Ini adalah PROYEK SUMBER Android, bukan APK yang sudah dikompilasi.
- APK belum dibangun atau diuji pada perangkat Android.
- Saat pertama kali digunakan, aplikasi memerlukan internet untuk memuat
  pustaka Supabase dari CDN dan berkomunikasi dengan Supabase.
- Pastikan kebijakan RLS dan SQL tambahan V10/V11 sudah diterapkan di project
  Supabase yang benar.
- Situs Netlify yang diberikan sebelumnya mengembalikan 401 saat diperiksa dari
  lingkungan eksternal. Paket ini memakai salinan lokal V11 agar layar aplikasi
  tidak bergantung pada akses Netlify tersebut.
- Jangan membagikan file proyek ini ke publik jika berisi konfigurasi aplikasi.

CARA MEMBANGUN APK (Windows / macOS / Linux)
--------------------------------------------
1. Pasang Node.js LTS dan Android Studio.
2. Ekstrak ZIP ini.
3. Buka terminal di folder hasil ekstrak.
4. Jalankan:
      npm install
      npx cap add android
      npx cap sync android
      npx cap open android
5. Android Studio akan membuka proyek Android.
6. Tunggu Gradle Sync selesai. Jika diminta, pasang Android SDK yang
   direkomendasikan Android Studio.
7. Untuk APK uji: pilih Build > Build Bundle(s) / APK(s) > Build APK(s).
8. Setelah build berhasil, Android Studio menampilkan lokasi file APK.

Struktur utama
--------------
www/index.html       Aplikasi JAMBUAA GARAGE V11
www/manifest.json    Metadata PWA
www/sw.js            Service worker
SQL_TAMBAHAN_*.sql   Skrip database dari paket V11

Jika ada perubahan pada file www, jalankan kembali:
      npx cap sync android

Catatan pengujian
-----------------
Sebelum dipakai untuk transaksi nyata, uji login/koneksi, tambah transaksi,
pencatatan pembayaran sebagian/lunas, riwayat pembayaran, pencarian pelanggan,
dan cetak/unduh nota pada perangkat Android. Perilaku printer dan unduhan bisa
berbeda antar perangkat dan perlu diuji.
