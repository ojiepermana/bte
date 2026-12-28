# 034 · Rilis macOS BTFS

**Pemilik** btfs · **Fase** Kandidat · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena semua lokasi P0, penggunaan memori dan integritas harus terbukti dalam satu paket.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pemilik BTFS dapat menilai kandidat P0 pada Mac Apple Silicon 16 GB dengan SSD lokal. TF01 dan TF13 memiliki bagian lintas paket tersendiri sebelum keputusan rilis.

**ID utama** BTFS-016

**Kontrak BTE yang dipakai** BTE-001, BTE-010, BTE-011, BTE-013, BTE-014, BTE-015, BTE-016, BTE-017, BTE-018, BTE-019, BTE-020

**Uji terkait** B01, B02, B03, B04, B05, TF01, TF02, TF03, TF04, TF05, TF06, TF07, TF08, TF09, TF10, TF11, TF12, TF13, TF14, TF15, TF16, TF17, TF18, TF19

**Prasyarat** [009 Worker file](009-btfs-worker-file.md), [022 Lokasi dan objek](022-btfs-lokasi-dan-objek.md), [027 Transfer antarremote](027-btfs-transfer-antarremote.md), [029 Transfer per file](029-btfs-transfer-per-file.md), [031 Antrean dan pemantauan](031-btfs-antrean-dan-pemantauan.md), [032 Profil dan perbandingan](032-btfs-profil-dan-perbandingan.md). Worker, lokasi P0, staging, mode, antrean dan profil menyediakan jalur TF01 sampai TF19. Pada tahap ini nilai bagian yang dapat diamati dalam satu paket.

**Paralel dan hambatan** Kandidat BDSM dapat dinilai sendiri. Kegagalan provider wajib, kebocoran, mutasi tanpa izin atau retry tanpa pemeriksaan menahan rilis.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Distribusi mandiri BTFS | Kandidat | planned |
| 2 | Aksesibilitas dan kinerja paket BTFS | Kandidat | planned |
| 3 | Anggaran beban transfer BTFS | Kandidat | planned |
| 4 | Ketahanan dan izin paket BTFS | Kandidat | planned |

## Kandidat

### 1. Distribusi mandiri BTFS · planned · needs a decision

Nilai bagian B05 dan TF01 pada mesin bersih. Paket memuat BTE, adapter, worker dan dependensi native sendiri tanpa host Chromium.

**Done when:** Tanpa BDSM, dua peluncuran memakai satu worker. Akun Keychain, database, antrean, latar dan transfer tetap bekerja setelah pembaruan. Pemulihan memakai paket serta skema kompatibel. Uninstall hanya menawarkan data sendiri, menjaga hasil dan menyisakan bukti versi yang dapat ditelusuri sebelum pelepasan.

- [ ] Rancang (spec): `/architect Distribusi mandiri BTFS`

### 2. Aksesibilitas dan kinerja paket BTFS · planned

Ukur build rilis bersama worker serta komponen native. Catat versi, latensi server, byte, biaya verifikasi, puncak disk dan RSS secara terpisah.

**Done when:** B01 dan TF19 membuktikan gulir dengan progres, keyboard untuk seluruh operasi seret, fokus, dua tema, kontras 4,5 banding 1, pembaca layar, pembesaran teks, pengurangan gerak dan latar. Dua panel dan 100.000 entri lokal tampil maksimal 2 detik, p95 lokal maksimal 150 ms dari 100 percobaan.

- [ ] Kembangkan: `/develop Aksesibilitas dan kinerja paket BTFS`

### 3. Anggaran beban transfer BTFS · planned

Ukur rerata CPU terhadap satu inti. Terapkan target usulan bagian 10 termasuk ritme progres, laju dan ETA.

**Done when:** Dalam 10 menit diam tanpa UI, CPU < 0,5% dan RSS maksimal 40 MiB. Dua transfer 100 Mbit/s total selama 15 menit memakai CPU < 20% dan RSS maksimal 250 MiB. File 100 GB ke target lambat mematuhi kuota staging dan buffer 16 MiB per pekerjaan. Seluruh 100 pekerjaan mendapat giliran. Rerata laju selama 60 detik tidak melampaui batas lebih dari 5%.

- [ ] Kembangkan: `/develop Anggaran beban transfer BTFS`

### 4. Ketahanan dan izin paket BTFS · planned

Periksa B02, integrasi B03, B04 pada AWS, MinIO dan R2 serta GCS terpisah. Gunakan akun baca dan tulis berbeda, data sintetis dan checksum independen.

**Done when:** Dalam 50 interupsi di sekitar checkpoint, publikasi, verifikasi dan hapus, tidak ada korupsi, campuran revisi, duplikasi terverifikasi atau hapus tanpa bukti. Hasil ambigu memberi tindakan. Migrasi gagal, staging rusak dan volume salah menahan mutasi. Diagnostik bersih dan reservasi berkonflik dihormati.

- [ ] Kembangkan: `/develop Ketahanan dan izin paket BTFS`
