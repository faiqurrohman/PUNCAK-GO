-- ============================================================================
-- Seed Data Awal: Wisata Desa Puncak Ratu
-- Jalankan setelah supabase/schema.sql pada Supabase SQL Editor.
-- ============================================================================

DO $$
DECLARE
    v_destination_id UUID := '11111111-1111-4111-8111-111111111111';
BEGIN
    -- 1. Profil Destinasi Wisata Desa Puncak Ratu
    INSERT INTO public.destinations (
        id,
        name,
        tagline,
        description,
        address,
        maps_url,
        whatsapp_number,
        qris_image_url,
        payment_instructions,
        operating_hours
    ) VALUES (
        v_destination_id,
        'Wisata Desa Puncak Ratu',
        'Pesona Panorama Bukit & Wisata Keluarga Pamekasan',
        'Wisata Desa Puncak Ratu adalah destinasi alam perbukitan yang menawarkan pemandangan hijau asri, gardu pandang, spot foto estetik, serta sentra kuliner dan produk UMKM lokal masyarakat Desa Tebul Barat.',
        'Desa Tebul Barat, Kec. Pegantenan, Kab. Pamekasan, Jawa Timur',
        'https://maps.google.com/?q=Wisata+Puncak+Ratu+Tebul+Barat+Pegantenan+Pamekasan',
        '6281234567890',
        NULL,
        'Scan QRIS resmi Wisata Desa Puncak Ratu melalui aplikasi mobile banking atau E-Wallet (Dana, OVO, GoPay, ShopeePay), lalu unggah bukti transfer sesuai total tagihan.',
        'Setiap Hari, 07.00 - 17.00 WIB'
    )
    ON CONFLICT (id) DO NOTHING;

    -- 2. Daftar Kategori Tiket Aktif (Reguler, Anak, Paket Spot Foto)
    INSERT INTO public.ticket_types (id, destination_id, name, description, price, is_active)
    VALUES
        (
            '22222222-2222-4222-8222-222222222201',
            v_destination_id,
            'Tiket Masuk Reguler',
            'Akses masuk kawasan wisata alam dan area gardu pandang untuk pengunjung dewasa/umum.',
            10000.00,
            TRUE
        ),
        (
            '22222222-2222-4222-8222-222222222202',
            v_destination_id,
            'Tiket Masuk Anak',
            'Tarif khusus pengunjung anak-anak usia 3 hingga 10 tahun.',
            5000.00,
            TRUE
        ),
        (
            '22222222-2222-4222-8222-222222222203',
            v_destination_id,
            'Paket Tiket + Spot Foto',
            'Tiket masuk reguler termasuk akses seluruh spot foto tematik Puncak Ratu.',
            20000.00,
            TRUE
        )
    ON CONFLICT (id) DO NOTHING;

    -- 3. Katalog Daya Tarik, Fasilitas Umum, dan Sentra Kuliner & UMKM
    INSERT INTO public.facilities (id, destination_id, title, category, description, image_url, is_available)
    VALUES
        (
            '33333333-3333-4333-8333-333333333301',
            v_destination_id,
            'Gardu Pandang Puncak Ratu',
            'daya_tarik',
            'Anjungan kayu di ketinggian bukit dengan panorama alam Pegantenan dan udara sejuk.',
            'assets/images/gardu_pandang.jpg',
            TRUE
        ),
        (
            '33333333-3333-4333-8333-333333333302',
            v_destination_id,
            'Spot Foto Tematik Bukit',
            'daya_tarik',
            'Berbagai instalasi foto estetik berlatar lembah dan langit senja Puncak Ratu.',
            'assets/images/spot_foto.jpg',
            TRUE
        ),
        (
            '33333333-3333-4333-8333-333333333303',
            v_destination_id,
            'Gazebo Kubah Taman',
            'fasilitas',
            'Deretan gazebo kubah estetik dengan tirai putih, alas rumput sintetis, dan taman bunga asri untuk bersantai bersama keluarga.',
            'assets/images/gazebo_kubah.jpg',
            TRUE
        ),
        (
            '33333333-3333-4333-8333-333333333304',
            v_destination_id,
            'Villa Segitiga Puncak Ratu',
            'fasilitas',
            'Kabin penginapan segitiga bergaya modern lengkap dengan teras dan balkon putih menghadap panorama perbukitan.',
            'assets/images/villa_segitiga.jpg',
            TRUE
        ),
        (
            '33333333-3333-4333-8333-333333333305',
            v_destination_id,
            'Sentra Kuliner Khas Madura',
            'kuliner_umkm',
            'Aneka jajanan tradisional, minuman hangat, dan kuliner lokal olahan warga Desa Tebul Barat.',
            NULL,
            TRUE
        ),
        (
            '33333333-3333-4333-8333-333333333306',
            v_destination_id,
            'Kios Oleh-Oleh UMKM Desa',
            'kuliner_umkm',
            'Produk kerajinan dan camilan kemasan hasil karya pelaku UMKM sekitar kawasan wisata.',
            NULL,
            TRUE
        )
    ON CONFLICT (id) DO NOTHING;

    -- 4. Contoh Ulasan Awal Pengunjung
    INSERT INTO public.reviews (id, destination_id, visitor_name, rating, comment, is_published)
    VALUES
        (
            '44444444-4444-4444-8444-444444444401',
            v_destination_id,
            'Rina Wulandari',
            5,
            'Pemandangannya sangat sejuk dan cocok untuk liburan keluarga di akhir pekan. Harga tiketnya juga terjangkau!',
            TRUE
        ),
        (
            '44444444-4444-4444-8444-444444444402',
            v_destination_id,
            'Ahmad Fauzi',
            5,
            'Spot fotonya bagus, akses jalan sudah nyaman, dan jajanan UMKM lokalnya enak-enak.',
            TRUE
        )
    ON CONFLICT (id) DO NOTHING;
END $$;

-- ============================================================================
-- CATATAN PEMBUATAN AKUN STAFF AWAL (FASE 1)
-- 1. Daftarkan user pengelola & pokdarwis melalui Supabase Auth (Dashboard/SignUp).
-- 2. Trigger handle_new_user() akan membuat profil ber-role 'wisatawan'.
-- 3. Promosikan role mereka melalui SQL Editor:
--
-- UPDATE public.profiles
-- SET role = 'pengelola'
-- WHERE email = 'pengelola@puncakratu.id';
--
-- UPDATE public.profiles
-- SET role = 'pokdarwis'
-- WHERE email = 'pokdarwis@puncakratu.id';
-- ============================================================================
