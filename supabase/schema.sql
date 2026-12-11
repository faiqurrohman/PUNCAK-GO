-- ============================================================================
-- Skema Database Supabase: Sistem Informasi dan Reservasi Wisata Desa Puncak Ratu
-- Sumber: Blueprint.md Bagian 6 & 6.1
-- ============================================================================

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
-- 5. FUNGSI RPC UNTUK MODE TAMU (GUEST CHECKOUT & CEK E-TICKET)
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

-- ==========================================
-- 6. KONFIGURASI SUPABASE STORAGE (BAGIAN 6.1)
-- ==========================================
INSERT INTO storage.buckets (id, name, public)
VALUES
    ('public-assets', 'public-assets', TRUE),
    ('payment-proofs', 'payment-proofs', FALSE)
ON CONFLICT (id) DO NOTHING;

-- Kebijakan bucket 'public-assets': publik dapat membaca, hanya 'pengelola' dapat menulis
CREATE POLICY "Public read public-assets" ON storage.objects
    FOR SELECT USING (bucket_id = 'public-assets');

CREATE POLICY "Pengelola insert public-assets" ON storage.objects
    FOR INSERT TO authenticated
    WITH CHECK (bucket_id = 'public-assets' AND public.get_my_role() = 'pengelola');

CREATE POLICY "Pengelola update public-assets" ON storage.objects
    FOR UPDATE TO authenticated
    USING (bucket_id = 'public-assets' AND public.get_my_role() = 'pengelola');

CREATE POLICY "Pengelola delete public-assets" ON storage.objects
    FOR DELETE TO authenticated
    USING (bucket_id = 'public-assets' AND public.get_my_role() = 'pengelola');

-- Kebijakan bucket 'payment-proofs': upload dari Mobile (anon & authenticated),
-- dan hanya dapat dilihat oleh pengelola, pokdarwis, atau pemilik objek terkait.
CREATE POLICY "Mobile upload payment-proofs" ON storage.objects
    FOR INSERT TO anon, authenticated
    WITH CHECK (bucket_id = 'payment-proofs');

CREATE POLICY "Staff and owner view payment-proofs" ON storage.objects
    FOR SELECT TO authenticated
    USING (
        bucket_id = 'payment-proofs'
        AND (
            public.get_my_role() IN ('pengelola', 'pokdarwis')
            OR auth.uid() = owner
        )
    );
