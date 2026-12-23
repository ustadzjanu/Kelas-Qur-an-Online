# Penyiapan Supabase — Kelas Qur'an Online

Dokumen ini menyiapkan fondasi autentikasi dan database. Integrasi ke antarmuka aplikasi lama dilakukan pada tahap berikutnya setelah proyek Supabase tersedia.

## 1. Buat proyek Supabase
1. Buat proyek baru di Supabase.
2. Simpan Project URL dan publishable/anon key dari Project Settings → API.
3. Jangan pernah menaruh `service_role` key di browser, repositori, atau variabel `NEXT_PUBLIC_*`.

## 2. Jalankan skema database
1. Buka SQL Editor pada proyek Supabase.
2. Jalankan seluruh isi `supabase/schema.sql`.
3. Periksa bahwa tabel `profiles`, `participants`, `weeks`, dan `submissions` terbentuk.
4. Pastikan Row Level Security (RLS) aktif pada semua tabel tersebut.

## 3. Konfigurasi autentikasi
Pada Authentication → URL Configuration:
- Site URL: alamat produksi Vercel setelah tersedia.
- Redirect URLs: alamat produksi dan alamat localhost untuk pengembangan.

Pada Authentication → Providers:
- Aktifkan Email.
- Aktifkan Google setelah OAuth Client ID dan Client Secret disiapkan di Google Cloud Console dan redirect URL Supabase didaftarkan.
- Untuk tahap uji coba, gunakan konfirmasi email. Jangan menonaktifkan perlindungan autentikasi hanya demi mempermudah pengujian.

## 4. Buat bucket rekaman
1. Buka Storage dan buat bucket privat bernama `setoran-audio`.
2. Jangan jadikan bucket publik.
3. Kebijakan unggah dan baca berdasarkan folder UID sudah disiapkan dalam `schema.sql`.
4. Simpan rekaman dengan pola nama objek `<UID pengguna>/<nama-file>`. Gunakan signed URL berdurasi pendek untuk pemutaran.

## 5. Tetapkan administrator pertama
Pendaftaran baru otomatis mendapat peran `santri`. Tidak ada pilihan peran pada formulir pendaftaran.
Setelah akun pimpinan dibuat dan emailnya terverifikasi, tetapkan peran awal melalui SQL Editor sebagai administrator proyek:

```sql
update public.profiles
set role = 'super_admin'
where user_id = (
  select id from auth.users
  where email = 'EMAIL_PIMPINAN'
);
```

Ganti `EMAIL_PIMPINAN` dengan alamat akun yang benar. Jalankan tindakan ini hanya oleh pemilik proyek. Jangan membuka kemampuan mengubah kolom role kepada pengguna biasa.

## 6. Variabel lingkungan
Salin `.env.example` ke `.env.local` saat aplikasi memakai bundler:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY`

Publishable/anon key memang boleh digunakan di browser hanya jika RLS aktif dan kebijakan sudah diuji. Jangan masukkan service role key.

## 7. Status dan batasan saat ini
- Skema awal mencakup profil, peserta, pekan setoran, setoran, dan penyimpanan rekaman privat.
- Role awal: `super_admin`, `admin`, `ustadz`, `santri`, `wali`.
- Relasi wali-anak belum dibuat; akun wali belum diberi akses ke data anak.
- Data dari penyimpanan bersama lama dan Google Spreadsheet belum dimigrasikan.
- Login Google untuk Supabase Auth terpisah dari OAuth Google Drive lama.
- Jangan gunakan sistem ini untuk data nyata sebelum uji RLS per role, alur reset kata sandi, konfirmasi email, dan akses file selesai.

## 8. Rencana integrasi berikutnya
1. Tambahkan Supabase JS SDK dan halaman daftar/masuk/keluar.
2. Ganti penyimpanan browser bersama dengan query database.
3. Terapkan tampilan dan tindakan berdasarkan role, sambil tetap mengandalkan RLS di database.
4. Pindahkan unggah rekaman ke Storage privat Supabase; integrasi Google Drive dapat dipertahankan sebagai opsi terpisah bila diperlukan.
5. Migrasikan data lama setelah rekonsiliasi dan pencadangan.
