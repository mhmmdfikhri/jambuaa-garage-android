JAMBUAA GARAGE V11 — PIUTANG & PEMBAYARAN
===========================================

Basis: file V10_Master_Pelanggan.zip yang diunggah. V11 mempertahankan modul V10, lalu menambahkan piutang, pembayaran lanjutan, riwayat pembayaran, dan pencarian riwayat servis.

FITUR V11
1. Daftar transaksi yang masih memiliki sisa tagihan.
2. Pencarian piutang berdasarkan nama pelanggan atau motor.
3. Pencatatan pembayaran sebagian/angsuran untuk transaksi terpilih.
4. Validasi nominal agar pembayaran tidak melebihi sisa tagihan.
5. RPC PostgreSQL mengunci baris transaksi (FOR UPDATE) agar pembayaran bersamaan tidak melampaui tagihan.
6. Riwayat pembayaran lanjutan lengkap dengan tanggal, metode, nominal, pelanggan, motor, dan referensi transaksi.
7. Pencarian riwayat servis berdasarkan pelanggan, motor, atau deskripsi servis.
8. Dashboard lama membaca kolom paid yang diperbarui setelah pembayaran.

PEMASANGAN
1. Backup database Supabase dan aplikasi.
2. Pastikan V10 sudah diterapkan, termasuk SQL_TAMBAHAN_V10_MASTER.sql.
3. Jalankan SQL_TAMBAHAN_V11_PIUTANG.sql satu kali di Supabase SQL Editor.
4. Deploy seluruh isi ZIP V11 ke hosting.
5. Tutup-buka PWA / refresh browser, lalu login.
6. Uji pada transaksi percobaan yang masih memiliki piutang: catat pembayaran sebagian, pastikan nilai paid naik dan sisa piutang turun. Uji juga pembayaran penuh dan pembayaran yang melebihi sisa (harus ditolak).

CATATAN PENTING
- Payment records V11 hanya mencatat pembayaran tambahan yang dibuat setelah fitur ini aktif. Nilai DP/paid awal dari transaksi lama tidak otomatis dipecah menjadi riwayat pembayaran.
- Fungsi memakai SECURITY INVOKER dan mengikuti RLS. Policy RLS tabel transactions harus mengizinkan user pemilik membaca dan memperbarui transaksi miliknya.
- Bila tabel transactions memiliki trigger atau constraint khusus yang mengubah paid, uji di staging terlebih dahulu.
- Riwayat servis yang ditampilkan berasal dari transaksi, bukan relasi kendaraan master yang di-join; pencarian memakai nama pelanggan, nama motor, dan deskripsi servis yang tersimpan pada transaksi.
- Belum ada fitur refund, penghapusan pembayaran, atau koreksi pembayaran. Jangan edit payment_records langsung; koreksi membutuhkan prosedur audit khusus pada versi berikutnya.
- Belum diuji langsung terhadap project Supabase/hosting pengguna.

ROADMAP V12
- Audit trail perubahan transaksi dan pembayaran.
- Koreksi / pembatalan transaksi dengan alasan dan jejak perubahan.
- Detail profil pelanggan dan kendaraan yang menampilkan seluruh servis per kendaraan.
- Ekspor laporan piutang dan pembayaran.
