Berikut versi ringkas dan rapi dalam format Markdown yang siap langsung Anda salin ke `README.md` untuk repositori GitHub proyek **Puncak Ratu**:

```markdown
# 🏞️ Sistem Informasi & Reservasi Wisata Desa Puncak Ratu

Aplikasi multi-platform untuk informasi destinasi wisata, katalog UMKM, serta pemesanan tiket dan validasi E-Ticket digital berbasis QRIS pada **Wisata Desa Puncak Ratu** (Desa Tebul Barat, Kec. Pegantenan, Kab. Pamekasan).

> Proyek Mata Kuliah **Technopreneurship**

---

## 🛠️ Tech Stack

- **Frontend Multi-Platform:** Flutter (Dart) — Android Mobile & Windows Desktop
- **Backend & Database:** Supabase (PostgreSQL, Auth, Storage, Row Level Security, RPC)

---

## ✨ Fitur Utama

### 📱 Aplikasi Mobile (Android — Wisatawan)
- **Mode Tamu (*Browse-Only*):** Lihat profil wisata, jam operasional, harga tiket, katalog daya tarik/fasilitas/UMKM, navigasi Google Maps, kontak WhatsApp Business, cek status E-Ticket (`Kode Booking + No. HP`), dan ulasan pengunjung.
- **Reservasi Tiket Online *(Wajib Login)*:** Pemesanan tiket terhubung ke akun pengguna (`user_id`), kalkulasi total otomatis, pembayaran QRIS/E-Wallet, unggah bukti transfer, serta penerbitan E-Ticket digital dengan kode unik (`PR-YYYYMMDD-XXXX`).

### 🖥️ Aplikasi Desktop (Windows — Pengelola & Pokdarwis)
- **Pokdarwis:** Dashboard statistik harian, pantau daftar reservasi *real-time*, dan check-in E-Ticket pengunjung (`confirmed` → `visited`).
- **Pengelola:** Semua akses Pokdarwis + verifikasi/tolak pembayaran QRIS, kelola (CRUD) profil wisata, harga tiket, fasilitas/UMKM, unggah gambar QRIS, serta moderasi ulasan.

---

## 🔐 Pembagian Peran (*Role-Based Access Control*)

| Role | Platform | Hak Akses Utama |
| :--- | :--- | :--- |
| `wisatawan` | Android Mobile | Jelajah informasi wisata (tamu) & pesan tiket, unggah bukti bayar, riwayat pesanan, kirim ulasan (akun terdaftar). |
| `pokdarwis` | Windows Desktop | Monitoring daftar pesanan & check-in E-Ticket di loket. |
| `pengelola` | Windows Desktop | Akses penuh: verifikasi pembayaran, CMS destinasi/tiket/UMKM, unggah QRIS, dan moderasi ulasan. |

---

## 🗄️ Arsitektur Database & Storage (Supabase)

- **Tabel Utama:** `profiles`, `destinations`, `ticket_types`, `facilities`, `bookings`, `reviews`
- **Otomatisasi:** Trigger pembuatan profil otomatis saat registrasi (`handle_new_user`) & generator kode booking (`generate_booking_code`)
- **Keamanan:** Proteksi **Row Level Security (RLS)** per peran & fungsi RPC `SECURITY DEFINER` (`check_eticket`, `attach_payment_proof`)
- **Storage Buckets:**
  - `public-assets` *(Public)* — Foto destinasi, UMKM, dan gambar QRIS resmi
  - `payment-proofs` *(Private)* — Bukti pembayaran transfer wisatawan

---

## 🚀 Cara Menjalankan Proyek

### 1. Konfigurasi Supabase
1. Buat proyek baru di [Supabase](https://supabase.com/).
2. Jalankan skrip SQL skema tabel, trigger, RLS, dan fungsi RPC pada **SQL Editor**.
3. Buat dua bucket di **Storage**: `public-assets` (Public) dan `payment-proofs` (Private).
4. Isi data awal destinasi Puncak Ratu dan atur kolom `role` pada tabel `profiles` menjadi `pengelola` atau `pokdarwis` untuk akun staff.

### 2. Instalasi & Menjalankan Aplikasi Flutter
1. Clone repositori ini:
   ```bash
   git clone [https://github.com/username/puncak-ratu-app.git](https://github.com/username/puncak-ratu-app.git)
   cd puncak-ratu-app

```

2. Install dependensi:
```bash
flutter pub get

```


3. Sesuaikan `SUPABASE_URL` dan `SUPABASE_ANON_KEY` pada konfigurasi environment proyek.
4. Jalankan aplikasi sesuai target platform:
```bash
# Android Mobile
flutter run -d android

# Windows Desktop
flutter run -d windows

## 👥 Tim Pengembang

1. **Abdullah Ghimbastiar Al-Harisi**
2. **Ardy**
3. **Moh. Rifqi**
4. **Ach. Fahriyanto**
5. **Faiqurrohman**
6. **Supriyandi**

