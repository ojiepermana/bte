# 033 · Rilis macOS BDSM

**Pemilik** bdsm · **Fase** Kandidat · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena paket lengkap harus membuktikan keamanan data, beban nyata dan pemulihan.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pemilik BDSM dapat menilai kandidat P0 secara mandiri di Mac Apple Silicon 16 GB dengan SSD lokal. Kelulusan kandidat mencakup bagian paket sendiri. Keputusan rilis masih memerlukan bukti isolasi dua arah.

**ID utama** BDSM-016

**Kontrak BTE yang dipakai** BTE-001, BTE-010, BTE-011, BTE-013, BTE-014, BTE-015, BTE-016, BTE-017, BTE-018, BTE-019

**Uji terkait** B01, B02, B03, B04, B05, AT01, AT02, AT03, AT04, AT05, AT06, AT07, AT08, AT09, AT10, AT11, AT12, AT13, AT14, AT15, AT16, AT17, AT18

**Prasyarat** [008 Worker unduhan](008-bdsm-worker-unduhan.md), [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md), [019 Bantuan Chromium](019-bdsm-bantuan-chromium.md), [021 Profil tujuan](021-bdsm-profil-tujuan.md), [024 Antrean dan batas laju](024-bdsm-antrean-dan-batas-laju.md), [026 Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md), [028 Otomasi berizin](028-bdsm-otomasi-berizin.md), [030 Jendela dan notifikasi](030-bdsm-jendela-dan-notifikasi.md). Worker, unduhan, Chromium, tujuan, antrean, mode, aturan dan jendela harus tersedia agar seluruh AT01 sampai AT18 dapat dinilai pada build rilis.

**Paralel dan hambatan** Kandidat BTFS dapat dinilai sendiri. Kegagalan P0, kebocoran rahasia, campuran revisi, pengiriman tanpa izin atau hapus prematur menahan rilis.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Distribusi mandiri BDSM | Kandidat | planned |
| 2 | Aksesibilitas dan kinerja paket BDSM | Kandidat | planned |
| 3 | Anggaran beban unduh dan kirim | Kandidat | planned |
| 4 | Ketahanan dan izin paket BDSM | Kandidat | planned |

## Kandidat

### 1. Distribusi mandiri BDSM · planned · needs a decision

Nilai bagian B05 pada mesin bersih dengan satu paket yang membawa BTE, adapter, worker, dependensi native dan host Chromium. Periksa pembaruan, pemulihan dan pelepasan instalasi.

**Done when:** Tanpa BTFS, akun Keychain, antrean, ekstensi, latar dan transfer tetap bekerja setelah pembaruan. Pemulihan memakai paket serta skema kompatibel. Pelepasan hanya menawarkan data sendiri dan menjaga hasil pengguna. Versi paket dan komponen dapat dilacak.

- [ ] Rancang (spec): `/architect Distribusi mandiri BDSM`

### 2. Aksesibilitas dan kinerja paket BDSM · planned

Ukur UI, worker, host dan memori native bersama. CPU 100% berarti satu inti. Catat versi, perangkat, beban, biaya verifikasi dan RSS puncak.

**Done when:** B01 dan AT01 membuktikan gulir, fokus, keyboard, pembaca layar, tema, kontras 4,5 banding 1 dan latar saat UI ditutup. Pada 100.000 entri, tampilan awal maksimal 2 detik dan p95 lokal maksimal 150 ms dari 100 percobaan. Semua ukuran bagian 4 terpenuhi.

- [ ] Kembangkan: `/develop Aksesibilitas dan kinerja paket BDSM`

### 3. Anggaran beban unduh dan kirim · planned

Bandingkan worker diam, jendela diam dan tiga unduhan bersama dua unggahan pada paket rilis.

**Done when:** Selama 10 menit diam, worker memakai rerata CPU < 0,5% dan RSS maksimal 40 MiB. Dengan jendela terbuka, rerata CPU < 1% dan RSS maksimal 120 MiB. Pada 100 Mbit/s selama 15 menit, CPU < 15% dan RSS maksimal 220 MiB. File 100 GB cocok, buffer isi maksimal 16 MiB per pekerjaan, 100 pekerjaan tetap maju dan rerata laju selama 60 detik tidak melampaui batas lebih dari 5%.

- [ ] Kembangkan: `/develop Anggaran beban unduh dan kirim`

### 4. Ketahanan dan izin paket BDSM · planned

Jalankan skenario penerimaan AT01 sampai AT18 pada data sintetis dengan akun uji dan checksum independen. Periksa B02, B03 HTTP serta transfer dan B04 AWS beserta satu endpoint lain.

**Done when:** Dalam 50 interupsi di sekitar checkpoint, publikasi, verifikasi dan hapus, tidak ada korupsi, campuran revisi, rentang hilang, duplikasi, pengiriman tanpa izin atau hapus tanpa bukti. Hasil ambigu menampilkan tindakan. Migrasi gagal menghentikan mutasi dan diagnostik bersih.

- [ ] Kembangkan: `/develop Ketahanan dan izin paket BDSM`
