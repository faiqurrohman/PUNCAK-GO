# Blueprint Arsitektur & Pengembangan Aplikasi
## Sistem Informasi dan Reservasi Wisata Desa Puncak Ratu

Dokumen ini adalah spesifikasi teknis siap pakai (*agent-ready*) untuk membangun **Sistem Informasi dan Reservasi Wisata Desa Puncak Ratu** menggunakan **Google Antigravity** (berdasarkan `SRS_Puncak_Ratu.docx` dan revisi arsitektur teknis).

---

## 1. Informasi Proyek

| Atribut | Detail |
| :--- | :--- |
| **Nama Proyek** | Sistem Informasi dan Reservasi Wisata Desa Puncak Ratu |
| **Objek Wisata** | Wisata Desa Puncak Ratu, Desa Tebul Barat, Kec. Pegantenan, Kab. Pamekasan |
| **Mata Kuliah** | Technopreneurship |
| **Tim Pengembang** | 1. Abdullah Ghimbastiar Al-Harisi \| 2. Ardy \| 3. Moh. Rifqi \| 4. Ach. Fahriyanto \| 5. Faiqurrohman \| 6. Supriyandi |
| **Tech Stack Terkunci** | **Flutter (Dart)** untuk Android Mobile & Windows Desktop, **Supabase** (PostgreSQL, Auth, Storage, RLS, RPC) |

---

## 2. Arsitektur Sistem & Ekosistem Multi-Platform

Sistem menggunakan arsitektur klien-server terpusat dengan **satu codebase/ekosistem Flutter** dan **satu backend Supabase** sehingga model data, logika validasi, dan integrasi API konsisten antara aplikasi Mobile dan Windows Desktop.

| Komponen Arsitektur | Platform & Stack | Aktor Pengguna | Tanggung Jawab & Fitur Utama |
| :--- | :--- | :--- | :--- |
| **Aplikasi Mobile** | Flutter (Android) | Wisatawan (Tamu *Browse-Only* / Akun Terdaftar) | • Mode Tamu (*Browse-Only*): melihat profil wisata, harga tiket, fasilitas, spot foto, UMKM (`FR-01` – `FR-03`), navigasi Google Maps (`FR-04`), kontak WhatsApp Business (`FR-09`), cek E-Ticket, dan ulasan (`FR-10`).<br>• Registrasi & Login **wajib untuk pemesanan tiket** (`FR-05` – `FR-08`) sehingga setiap reservasi, bukti pembayaran QRIS/E-Wallet, dan E-Ticket terhubung ke `user_id` dan tersinkron di profil pengguna. |
| **Aplikasi Desktop** | Flutter (Windows Desktop) | Pengelola Wisata & Pokdarwis (Wajib Login) | • Autentikasi khusus staff dengan validasi peran (`NFR-04`).<br>• Monitoring daftar reservasi masuk secara *real-time* (`FR-11`).<br>• Verifikasi pembayaran QRIS/E-Wallet (khusus `pengelola`) dan check-in E-Ticket pengunjung (`pengelola` & `pokdarwis`).<br>• Pengelolaan (CRUD) profil destinasi, harga tiket, fasilitas/UMKM, serta moderasi ulasan khusus `pengelola` (`FR-12`). |
| **Backend & Database** | Supabase (PostgreSQL, Auth, Storage) | Sistem & API Service | • Layanan Auth (Login, Register, Reset Password, Manajemen Token Sesi).<br>• Penyimpanan relasional (`profiles`, `destinations`, `ticket_types`, `facilities`, `bookings`, `reviews`).<br>• Object Storage: bucket `public-assets` (foto wisata & QRIS) dan `payment-proofs` (bukti transfer).<br>• Row Level Security (RLS) dan fungsi RPC `SECURITY DEFINER` untuk keamanan data wisatawan (`NFR-04`). |

---

## 3. Autentikasi, Manajemen Peran & Matriks Hak Akses (NFR-04)

Autentikasi menggunakan **Supabase Auth (Email & Password)** yang otomatis membuat baris di `public.profiles` melalui *database trigger*.

### 3.1 Pembagian Peran (*Role-Based Access Control*)

| Role | Platform | Status Login | Hak Akses & Batasan |
| :--- | :--- | :--- | :--- |
| `wisatawan` | Mobile (Android) | Wajib saat Pesan Tiket (Mode Tamu *Browse-Only*) | • **Mode Tamu (*Browse-Only*):** Melihat informasi wisata, harga tiket, fasilitas/UMKM, Google Maps, WhatsApp, cek E-Ticket dengan Kode Booking + No. HP (`check_eticket`), dan membaca/mengirim ulasan. **Tidak dapat membuat pesanan tiket sebelum login.**<br>• **Akun Terdaftar:** Seluruh akses Mode Tamu ditambah pemesanan tiket (`bookings` dengan `user_id`), unggah bukti bayar (`payment-proofs`), riwayat pemesanan, edit profil, ubah sandi, dan riwayat ulasan sendiri. |
| `pokdarwis` | Windows Desktop | Wajib Login | • **Diizinkan:** Melihat `DashboardWindow`, memantau daftar reservasi (`BookingManagerWindow`), dan melakukan **Check-In E-Ticket** (`confirmed` → `visited`).<br>• **Dibatasi/Disembunyikan:** Tidak dapat mengakses `DestinationCMSWindow`, `ReviewModerationWindow`, atau mengubah/memverifikasi status pembayaran. |
| `pengelola` | Windows Desktop | Wajib Login | • **Akses Penuh:** Semua akses `pokdarwis` ditambah verifikasi/tolak pembayaran (`waiting_verify` → `confirmed`/`cancelled`), CRUD profil destinasi, harga tiket, fasilitas/UMKM, unggah QRIS, dan moderasi ulasan (`is_published`). |

### 3.2 Alur Login & Validasi Sesi
1. **Login Aplikasi Windows (Pengelola & Pokdarwis):** Buka `LoginWindow` → input Email & Password → `signInWithPassword` → baca `role` dari `public.profiles`. Jika `pengelola` atau `pokdarwis`, arahkan ke `DashboardWindow` sesuai hak akses menu. Jika `wisatawan`, tolak akses, tampilkan pesan peringatan, dan panggil `signOut()`.
2. **Login, Registrasi & Gerbang Checkout Mobile (Wisatawan):** Pengguna baru melihat `OnboardingScreen` (pertama kali) lalu dapat langsung masuk ke Beranda dalam Mode Tamu (*Browse-Only*) atau membuka `LoginScreen` / `RegisterScreen`. Ketika Mode Tamu menekan tombol **Pesan Tiket**, aplikasi menampilkan dialog ajakan Masuk / Daftar akun terlebih dahulu dan langsung meneruskan ke `BookingFormScreen` setelah login berhasil sehingga `user_id` selalu tercatat pada pesanan baru.
3. **Logout & Sesi Kedaluwarsa:** Tombol Logout tersedia di header aplikasi Windows dan halaman `ProfileScreen` Mobile untuk menghapus token sesi lokal. Jika token kedaluwarsa, arahkan otomatis ke halaman login.

---

## 4. Pemetaan Kebutuhan Fungsional SRS ke Modul Aplikasi

| Modul Sistem | ID SRS | Platform | Spesifikasi Teknis & Alur Data |
| :--- | :--- | :--- | :--- |
| **Autentikasi & Profil** | `NFR-04` | Mobile & Windows | Login/Register email & password, validasi role (`wisatawan`, `pengelola`, `pokdarwis`), dan proteksi RLS/RPC database. |
| **Profil & Info Umum Wisata** | `FR-01`, `FR-12` | Mobile & Windows | Menampilkan deskripsi Wisata Desa Puncak Ratu, jam operasional, dan alamat Desa Tebul Barat; dikelola melalui CMS Windows oleh `pengelola`. |
| **Informasi Harga Tiket** | `FR-02`, `FR-12` | Mobile & Windows | Daftar kategori tiket aktif (Reguler, Anak, Paket Spot Foto) beserta tarif; `pengelola` dapat menambah/mengubah/nonaktifkan harga. |
| **Fasilitas, Daya Tarik & UMKM** | `FR-03`, `FR-12` | Mobile & Windows | Katalog panorama bukit, gardu pandang, spot foto, wisata keluarga, serta daftar produk kuliner & UMKM sekitar wisata. |
| **Integrasi Lokasi Maps** | `FR-04` | Mobile | Tombol navigasi langsung yang membuka tautan koordinat resmi Puncak Ratu pada aplikasi Google Maps (`url_launcher`). |
| **Reservasi Tiket Online** | `FR-05`, `FR-06` | Mobile & Windows | Formulir booking (jenis tiket, tanggal kunjungan, jumlah tiket, nama, no. HP ter-normalisasi) hanya dapat diakses setelah login dan tersimpan ke tabel `bookings` dengan `user_id` pengguna terautentikasi. |
| **Pembayaran Digital QRIS** | `FR-07` | Mobile & Windows | Menampilkan gambar QRIS resmi/instruksi E-Wallet, kalkulasi total bayar otomatis, dan unggah bukti transfer ke bucket `payment-proofs`. |
| **Konfirmasi & E-Ticket** | `FR-08`, `FR-09` | Mobile & Windows | Penerbitan kode unik E-Ticket otomatis (`PR-YYYYMMDD-XXXX`), tombol konfirmasi ke WhatsApp Business pengelola, serta check-in loket. |
| **Monitoring & Ulasan** | `FR-10`, `FR-11` | Mobile & Windows | Wisatawan mengirim rating (`1–5`) dan komentar; staff memantau pesanan masuk; `pengelola` memoderasi publikasi ulasan. |

---

## 5. Blueprint Struktur Layar & Antarmuka Pengguna

### 5.1 Aplikasi Mobile (Flutter Android — Wisatawan)
- `SplashScreen` & `OnboardingScreen`: Inisialisasi `Supabase.initialize`, memuat konfigurasi awal wisata, menampilkan pengenalan singkat pada peluncuran pertama, dan mengarahkan ke Beranda.
- `LoginScreen` & `RegisterScreen`: Form masuk (Email/Password), pendaftaran akun baru wisatawan, fitur lupa password, serta opsi **Jelajahi sebagai Tamu** (*Browse-Only*). Juga mendukung mode return ke alur checkout setelah login/daftar berhasil.
- `HomeScreen`: Banner utama Wisata Desa Puncak Ratu dengan status buka/tutup, kartu pesanan aktif, jam operasional, ringkasan rating & ulasan terbaru, preview tiket (*wajib login saat dipesan*), dan tombol aksi cepat (*Pesan Tiket*, *Buka Google Maps*, *Hubungi WhatsApp Business*).
- `ExploreScreen`: Katalog visual berbasis tab kategori (*Daya Tarik Wisata*, *Fasilitas Umum*, dan *Sentra Kuliner & UMKM Lokal*) lengkap dengan pencarian dan modal detail item.
- `TicketListScreen` & `BookingFormScreen`: Daftar tiket aktif yang dapat dilihat oleh semua pengunjung; saat Mode Tamu menekan pesan tiket, gerbang autentikasi mengarahkan ke Masuk/Daftar terlebih dahulu sebelum membuka `BookingFormScreen` (pilihan jenis tiket, quick date chips, kalender, jumlah tiket, konfirmasi pesanan, dan kalkulasi total otomatis).
- `PaymentAndETicketScreen`: Tampilan QR Code E-Ticket digital dengan kode booking unik, fitur bagikan/simpan E-Ticket, gambar QRIS & tombol simpan/bagikan QRIS, unggah bukti pembayaran (ke bucket `payment-proofs`), dan tombol konfirmasi WhatsApp.
- `CheckTicketScreen` & `ProfileScreen`: Pencarian status E-Ticket menggunakan kombinasi **Kode Booking + Nomor HP** (memanggil RPC `check_eticket`), daftar tiket terakhir di perangkat, edit profil, ubah kata sandi, filter riwayat tiket akun terdaftar, FAQ, dan tombol Logout.
- `ReviewScreen`: Daftar ulasan terpublikasi (`is_published = true`) serta formulir pemberian rating bintang (`1–5`) dan komentar pengalaman wisata.

### 5.2 Aplikasi Windows Desktop (Flutter Windows — Pengelola & Pokdarwis)
- `LoginWindow`: Gerbang masuk wajib bagi staff dengan input Email, Password, validasi role `'pengelola'` / `'pokdarwis'`, dan penanganan pesan kesalahan.
- `DashboardWindow`: Ringkasan statistik harian (jumlah pesanan masuk, total pengunjung terkonfirmasi, estimasi pendapatan tiket) dan navigasi sidebar sesuai role.
- `BookingManagerWindow`: Tabel interaktif daftar seluruh pemesanan tiket, filter tanggal kunjungan & status (`pending_payment`, `waiting_verify`, `confirmed`, `visited`, `cancelled`), pencarian kode booking, preview bukti transfer, tombol verifikasi pembayaran (khusus `pengelola`), dan tombol check-in (`pengelola` & `pokdarwis`).
- `DestinationCMSWindow` *(Khusus `pengelola`)*: Formulir pembaruan profil Puncak Ratu, tautan Google Maps, nomor WhatsApp Business, unggah gambar QRIS (ke bucket `public-assets`), serta manajemen (Tambah/Edit/Hapus) harga tiket dan fasilitas/UMKM.
- `ReviewModerationWindow` *(Khusus `pengelola`)*: Daftar ulasan pengunjung dengan kontrol publikasi (`is_published` toggle) serta bar atas informasi akun staff aktif dan tombol Logout.

---

## 6. Rancangan Skema Database Supabase (SQL Siap Pakai)

Seluruh ID menggunakan `UUID` agar seragam dengan `auth.users` Supabase. Jalankan skema di bawah ini pada **Supabase SQL Editor** di Fase 1:

```sql
-- ==========================================
-- 1. ENUM & EXTENSIONS
-- ==========================================
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

CREATE TYPE user_role AS ENUM ('wisatawan', 'pengelola', 'pokdarwis');
CREATE TYPE facility_category AS ENUM ('daya_tarik', 'fasilitas', 'kuliner_umkm');
CREATE TYPE booking_status AS ENUM ('pending_payment', 'waiting_verify', 'confirmed', 'visited', 'cancelled');

-- ==========================================
-- 2. TABEL UTAMA
-- ==========================================
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    full_name TEXT NOT NULL,
    email TEXT UNIQUE NOT NULL,
    phone TEXT,
    role user_role NOT NULL DEFAULT 'wisatawan',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.destinations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    tagline TEXT,
    description TEXT,
    address TEXT,
    maps_url TEXT,
    whatsapp_number TEXT,
    qris_image_url TEXT,
    payment_instructions TEXT,
    operating_hours TEXT
);

CREATE TABLE public.ticket_types (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    destination_id UUID NOT NULL REFERENCES public.destinations(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    description TEXT,
    price NUMERIC(12, 2) NOT NULL CHECK (price >= 0),
    is_active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE public.facilities (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    destination_id UUID NOT NULL REFERENCES public.destinations(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    category facility_category NOT NULL,
    description TEXT,
    image_url TEXT,
    is_available BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE public.bookings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    booking_code TEXT UNIQUE NOT NULL,
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    ticket_type_id UUID NOT NULL REFERENCES public.ticket_types(id) ON DELETE RESTRICT,
    visitor_name TEXT NOT NULL,
    visitor_phone TEXT NOT NULL,
    visit_date DATE NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price NUMERIC(12, 2) NOT NULL,
    total_amount NUMERIC(12, 2) NOT NULL,
    payment_method TEXT DEFAULT 'QRIS',
    payment_proof_url TEXT,
    status booking_status NOT NULL DEFAULT 'pending_payment',
    verified_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE public.reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    destination_id UUID NOT NULL REFERENCES public.destinations(id) ON DELETE CASCADE,
    user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    booking_code TEXT,
    visitor_name TEXT NOT NULL,
    rating INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
    comment TEXT,
    is_published BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- ==========================================
-- 3. TRIGGER OTOMATIS (AUTH & KODE BOOKING)
-- ==========================================
-- Trigger buat profil otomatis saat user register di Supabase Auth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, full_name, email, phone, role)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Wisatawan'),
        NEW.email,
        NEW.raw_user_meta_data->>'phone',
        'wisatawan'
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Trigger generate kode unik PR-YYYYMMDD-XXXX otomatis
CREATE OR REPLACE FUNCTION public.generate_booking_code()
RETURNS TRIGGER AS $$
DECLARE
    date_part TEXT := TO_CHAR(NOW() AT TIME ZONE 'Asia/Jakarta', 'YYYYMMDD');
    rand_part TEXT;
    candidate TEXT;
BEGIN
    IF NEW.booking_code IS NULL OR NEW.booking_code = '' THEN
        LOOP
            rand_part := UPPER(SUBSTRING(MD5(RANDOM()::TEXT) FROM 1 FOR 4));
            candidate := 'PR-' || date_part || '-' || rand_part;
            EXIT WHEN NOT EXISTS (SELECT 1 FROM public.bookings WHERE booking_code = candidate);
        END LOOP;
        NEW.booking_code := candidate;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER before_insert_booking_code
    BEFORE INSERT ON public.bookings
    FOR EACH ROW EXECUTE FUNCTION public.generate_booking_code();

-- ==========================================
-- 4. ROW LEVEL SECURITY (RLS) & HELPER
-- ==========================================
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.destinations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.ticket_types ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.facilities ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.get_my_role()
RETURNS user_role AS $$
    SELECT role FROM public.profiles WHERE id = auth.uid();
$$ LANGUAGE sql STABLE SECURITY DEFINER;

-- Profiles: lihat/ubah milik sendiri; staff bisa lihat semua profil
CREATE POLICY "Users view own profile" ON public.profiles
    FOR SELECT USING (auth.uid() = id OR public.get_my_role() IN ('pengelola', 'pokdarwis'));
CREATE POLICY "Users update own profile" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);

-- Destinations, Ticket Types, Facilities: publik bisa baca; hanya pengelola bisa CRUD
CREATE POLICY "Public read destinations" ON public.destinations FOR SELECT USING (TRUE);
CREATE POLICY "Pengelola manage destinations" ON public.destinations
    FOR ALL USING (public.get_my_role() = 'pengelola');

CREATE POLICY "Public read tickets" ON public.ticket_types FOR SELECT USING (TRUE);
CREATE POLICY "Pengelola manage tickets" ON public.ticket_types
    FOR ALL USING (public.get_my_role() = 'pengelola');

CREATE POLICY "Public read facilities" ON public.facilities FOR SELECT USING (TRUE);
CREATE POLICY "Pengelola manage facilities" ON public.facilities
    FOR ALL USING (public.get_my_role() = 'pengelola');

-- Bookings: wisatawan login lihat milik sendiri; staff lihat semua; update terbatas per role
CREATE POLICY "View bookings" ON public.bookings
    FOR SELECT USING (auth.uid() = user_id OR public.get_my_role() IN ('pengelola', 'pokdarwis'));
CREATE POLICY "Auth users create booking" ON public.bookings
    FOR INSERT WITH CHECK (auth.uid() = user_id);
CREATE POLICY "Staff update bookings" ON public.bookings
    FOR UPDATE USING (public.get_my_role() IN ('pengelola', 'pokdarwis'));
CREATE POLICY "Users cancel own pending booking" ON public.bookings
    FOR UPDATE TO authenticated
    USING (auth.uid() = user_id AND status = 'pending_payment')
    WITH CHECK (auth.uid() = user_id AND status = 'cancelled');

-- Reviews: publik baca yang published; pengelola moderasi semua; tamu/user bisa kirim ulasan
CREATE POLICY "Public read published reviews" ON public.reviews
    FOR SELECT USING (is_published = TRUE OR public.get_my_role() = 'pengelola');
CREATE POLICY "Anyone can insert review" ON public.reviews
    FOR INSERT WITH CHECK (TRUE);
CREATE POLICY "Pengelola moderate reviews" ON public.reviews
    FOR UPDATE USING (public.get_my_role() = 'pengelola');

-- ==========================================
-- 5. FUNGSI RPC CEK E-TICKET, BUKTI BAYAR & KOMPATIBILITAS GUEST
-- (Catatan: Pada alur Mobile terbaru, pemesanan tiket mewajibkan login sehingga insert langsung memakai user_id;
--  create_guest_booking tetap disediakan di database sebagai kompatibilitas opsional.)
-- ==========================================
CREATE OR REPLACE FUNCTION public.create_guest_booking(
    p_ticket_type_id UUID,
    p_visitor_name TEXT,
    p_visitor_phone TEXT,
    p_visit_date DATE,
    p_quantity INT,
    p_payment_method TEXT DEFAULT 'QRIS'
)
RETURNS public.bookings AS $$
DECLARE
    v_price NUMERIC(12, 2);
    v_booking public.bookings;
BEGIN
    SELECT price INTO v_price FROM public.ticket_types WHERE id = p_ticket_type_id AND is_active = TRUE;
    IF v_price IS NULL THEN
        RAISE EXCEPTION 'Jenis tiket tidak ditemukan atau tidak aktif';
    END IF;

    INSERT INTO public.bookings (
        booking_code, user_id, ticket_type_id, visitor_name, visitor_phone,
        visit_date, quantity, unit_price, total_amount, payment_method, status
    ) VALUES (
        '', auth.uid(), p_ticket_type_id, p_visitor_name, p_visitor_phone,
        p_visit_date, p_quantity, v_price, v_price * p_quantity, p_payment_method, 'pending_payment'
    ) RETURNING * INTO v_booking;

    RETURN v_booking;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.attach_payment_proof(
    p_booking_code TEXT,
    p_visitor_phone TEXT,
    p_payment_proof_url TEXT
)
RETURNS public.bookings AS $$
DECLARE
    v_booking public.bookings;
BEGIN
    UPDATE public.bookings
    SET payment_proof_url = p_payment_proof_url,
        status = 'waiting_verify'
    WHERE booking_code = p_booking_code
      AND visitor_phone = p_visitor_phone
    RETURNING * INTO v_booking;

    IF v_booking IS NULL THEN
        RAISE EXCEPTION 'Data booking tidak ditemukan atau nomor HP tidak cocok';
    END IF;
    RETURN v_booking;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE FUNCTION public.check_eticket(
    p_booking_code TEXT,
    p_visitor_phone TEXT
)
RETURNS SETOF public.bookings AS $$
    SELECT * FROM public.bookings
    WHERE booking_code = p_booking_code
      AND visitor_phone = p_visitor_phone;
$$ LANGUAGE sql STABLE SECURITY DEFINER;
```

### 6.1 Konfigurasi Supabase Storage
Buat dua bucket di **Supabase Storage**:
1. `public-assets` *(Public Bucket)*: menyimpan foto fasilitas, daya tarik wisata, UMKM, dan gambar QRIS resmi. Akses tulis (`INSERT`/`UPDATE`/`DELETE`) hanya untuk role `pengelola`.
2. `payment-proofs` *(Private/Authenticated + Anon Upload)*: menyimpan foto bukti transfer pembayaran. Diizinkan upload dari aplikasi Mobile, dan hanya dapat dilihat oleh `pengelola`, `pokdarwis`, atau pemilik sesi terkait.

---

## 7. Tahapan Implementasi & Standar Kualitas

### 7.1 Fase Pengerjaan (Urutan Eksekusi di Google Antigravity)
1. **Fase 1 — Konfigurasi Database & Autentikasi:** Jalankan skema SQL, trigger, RLS, dan fungsi RPC di Supabase; buat bucket `public-assets` & `payment-proofs`; isi data awal destinasi Puncak Ratu + buat akun awal `pengelola` dan `pokdarwis` (ubah kolom `role` di tabel `profiles`).
2. **Fase 2 — Pengembangan Aplikasi Mobile (Flutter Android):** Bangun seluruh layar wisatawan (`SplashScreen` s.d. `ReviewScreen`), integrasi `url_launcher` untuk Google Maps & WhatsApp Business, gerbang login sebelum pemesanan tiket (`BookingFormScreen` dengan `user_id` terautentikasi), unggah bukti bayar ke `payment-proofs`, QR Code E-Ticket, dan `check_eticket`.
3. **Fase 3 — Pengembangan Aplikasi Windows Desktop (Flutter Windows):** Bangun `LoginWindow`, `DashboardWindow`, `BookingManagerWindow` (real-time stream/polling + check-in + verifikasi bayar), `DestinationCMSWindow` (khusus `pengelola`), dan `ReviewModerationWindow` (khusus `pengelola`).
4. **Fase 4 — Validasi Penerimaan & Pengujian Non-Fungsional:** Uji seluruh 12 kriteria fungsional (`FR-01` – `FR-12`) termasuk pembatasan Mode Tamu (*Browse-Only* tidak bisa pesan sebelum login) dan alur akun terdaftar, serta pastikan target kualitas non-fungsional terpenuhi.

### 7.2 Target Standar Kualitas Non-Fungsional (`NFR-01` s.d. `NFR-04`)
- **NFR-01 (Aksesibilitas):** Sistem berjalan responsif pada perangkat ponsel (Android) dan komputer desktop (Windows) melalui koneksi internet.
- **NFR-02 (Kemudahan Penggunaan):** Antarmuka bersih dengan navigasi langsung tanpa langkah berbelit bagi wisatawan maupun pengelola desa.
- **NFR-03 (Kinerja):** Halaman utama dan katalog informasi wisata dimuat maksimal dalam waktu **3 detik** pada kondisi pengujian normal.
- **NFR-04 (Keamanan Data):** Data reservasi dan identitas wisatawan terlindungi autentikasi berbasis peran, kebijakan RLS, serta fungsi RPC `SECURITY DEFINER`.
