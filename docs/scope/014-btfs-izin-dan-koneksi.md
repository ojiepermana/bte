# 014 · Izin dan koneksi

**Pemilik** btfs · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** M karena izin harus berlaku untuk semua pintu masuk.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menyimpan profil koneksi dan menguji izin per operasi. Profil lokal menjadi awal. Lokasi jaringan menyusul saat adapter siap.

**ID utama** BTFS-003, BTFS-004

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-006, BTE-012, BTE-017, BTE-019

**Uji terkait** TF03, TF04, TF14, TF17

**Prasyarat** [011 Salin antarpanel](011-btfs-salin-antarpanel.md). Panel dan simulasi menyediakan identitas lokasi serta konteks tindakan yang perlu dibatasi.

**Paralel dan hambatan** Perluasan adapter BTE bisa berjalan terpisah. Izin tak diketahui, perubahan host key atau versi profil menahan tindakan terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Koneksi berversi dan uji akses | Akses | in-progress |
| 2 | Perlindungan produksi di worker | Akses | in-progress |

## Akses

### 1. Koneksi berversi dan uji akses · in-progress

Pisahkan keterjangkauan, autentikasi, daftar, baca, tulis, resume, verifikasi dan pembersihan per alias, akun, lingkungan dan akar.

**Done when:** Hasil bertanggal menyebut operasi yang diizinkan. Profil baca saja tetap dapat membaca. Uji tulis hanya dengan izin memakai item unik dan melaporkan sisa. Profil berubah membatalkan izin lama. Jika akses putus, pekerjaan menunggu akun yang sama.

- [x] Rancang (spec): `/architect Koneksi berversi dan uji akses` · [0003](../specs/btfs/0003-izin-koneksi.md)
- [x] /develop Koneksi berversi dan uji akses
    - [x] Revisi dan uji baca (AC-1)
    - [x] Uji tulis dan akun (AC-2, AC-3)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

### 2. Perlindungan produksi di worker · in-progress

Batasi operasi pada irisan hak profil dan server, termasuk saat berasal dari panel, seret, profil tersimpan atau antrean lama.

**Done when:** Baca saja menolak setiap mutasi termasuk uji tulis. Produksi menolak FTP biasa, meminta pratinjau baru, konfirmasi alias dan jumlah, serta izin khusus untuk timpa atau hapus. Tidak ada hapus produksi tanpa pengguna. Perubahan hak membatalkan konfirmasi.

- [x] Rancang (spec): `/architect Perlindungan produksi di worker` · [0003](../specs/btfs/0003-izin-koneksi.md)
- [x] /develop Perlindungan produksi di worker
    - [x] Hak efektif (AC-4)
    - [x] Persetujuan produksi (AC-5)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

[Kode](../../apps/btfs/) · [Verifikasi](014-btfs-izin-dan-koneksi/development-report.md) · [Review](014-btfs-izin-dan-koneksi/review-report.md) · [Uji](014-btfs-izin-dan-koneksi/test-report.md) · [Laporan](014-btfs-izin-dan-koneksi/final-report.md)
