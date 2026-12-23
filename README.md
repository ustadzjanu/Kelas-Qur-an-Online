# Kelas Qur'an Online

Aplikasi pencatatan progres hafalan Juz 'Amma, setoran mingguan, koreksi ustadz, dan rekaman.

## Status proyek
Aplikasi saat ini masih berupa halaman HTML statis. Fondasi autentikasi dan database Supabase sedang disiapkan pada cabang `feat/supabase-auth-foundation`; antarmuka lama belum terhubung ke Supabase.

## Dokumentasi
- [Penyiapan Supabase](docs/SUPABASE_SETUP.md)
- [Skema database dan kebijakan RLS](supabase/schema.sql)
- [Contoh variabel lingkungan](.env.example)

## Keamanan
- Pendaftaran baru mendapat role `santri` secara otomatis.
- Hak akses data ditegakkan dengan Row Level Security (RLS), bukan hanya menyembunyikan tombol di antarmuka.
- Jangan pernah menaruh Supabase service role key di kode sisi browser atau repositori.
