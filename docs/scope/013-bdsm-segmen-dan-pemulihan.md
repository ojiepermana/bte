# 013 · Segmen dan pemulihan

**Pemilik** bdsm · **Fase** Pemulihan · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** L karena segmen bisa selesai acak dan tautan dapat berganti saat proses berhenti.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat melanjutkan HTTP dari rentang yang benar dan mengendalikan banyak file. Penyambungan akun Site dan bantuan browser menyusul.

**ID utama** BDSM-004, BDSM-005, BDSM-006

**Kontrak BTE yang dipakai** BTE-010, BTE-017, BTE-019

**Uji terkait** B03, AT02, AT03, AT04, AT05, AT06, AT15, AT16, AT17

**Prasyarat** [010 Unduhan pertama](010-bdsm-unduhan-pertama.md). File kerja, bukti generasi dan publikasi lokal menentukan kapan rentang boleh menjadi hasil.

**Paralel dan hambatan** Pengaturan koneksi BTFS bisa maju sendiri. Tanpa bukti kesinambungan, pertahankan parsial dan tawarkan unduhan baru terpisah.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Segmen HTTP dan batas koneksi | Pemulihan | done |
| 2 | Lanjut web berdasarkan revisi | Pemulihan | done |
| 3 | Pemulihan segmen dan kendali massal | Pemulihan | done |

## Pemulihan

### 1. Segmen HTTP dan batas koneksi · done

Bagi rentang setelah percobaan nyata dan bukti revisi yang sama. Gunakan offset 64 bit dan ukur manfaat penambahan koneksi.

**Done when:** Dua koneksi awal naik hanya jika bermanfaat, maksimal delapan per file, delapan per host dan 16 global. Segmen tidak tumpang tindih. B03 mencakup HTTP paralel di atas 4 GB dan pembatalan tanpa callback menggantung. Respons 200 untuk file baru memakai satu aliran.

- [x] Rancang (spec): `/architect Segmen HTTP dan batas koneksi` · [0003](../specs/bdsm/0003-segmen-http.md)
- [x] /develop Segmen HTTP dan batas koneksi
    - [x] Probe dan pembagian (AC-1)
    - [x] Laju dan batas (AC-1)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Lanjut web berdasarkan revisi · done

Gunakan identitas file, akun, revisi atau validator kuat untuk representasi yang sama. Tautan baru tidak otomatis membuktikan isi.

**Done when:** Hanya 206 dengan revisi, encoding, Content-Range, total dan panjang sah boleh menyambung. Respons 200, 206 salah atau revisi berbeda tidak menambah byte parsial. Pada 416, hanya rentang lengkap terverifikasi boleh selesai. Laman login ditolak dan ukuran tak diketahui tidak menghasilkan persentase.

- [x] Rancang (spec): `/architect Lanjut web berdasarkan revisi` · [0003](../specs/bdsm/0003-segmen-http.md)
- [x] /develop Lanjut web berdasarkan revisi
    - [x] Validator dan panjang (AC-2)
    - [x] Respons gagal (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 3. Pemulihan segmen dan kendali massal · done

Jelaskan pilihan sah dan yang dilewati saat jeda, lanjut, batal, ubah urutan atau retry. Batalkan dengan opsi menyimpan bagian.

**Done when:** Flush mendahului checkpoint tiap 2 detik atau 16 MiB perubahan, mana lebih awal. Segmen acak pulih tanpa mengambil ulang byte sah. Disk penuh, sleep atau volume lepas menghentikan tulis sampai identitas dan izin pulih. Hash akhir cocok dan jeda manual bertahan.

- [x] /develop Pemulihan segmen dan kendali massal
    - [x] Checkpoint dan hash (AC-3)
    - [x] Kendali pilihan (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

[Kode](../../apps/bdsm/) · [Laporan](013-bdsm-segmen-dan-pemulihan/final-report.md)
