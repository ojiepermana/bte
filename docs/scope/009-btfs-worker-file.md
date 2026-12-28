# 009 · Worker file

**Pemilik** btfs · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** M karena data panel, persetujuan dan pekerjaan harus pulih bersama.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menutup dan membuka BTFS tanpa kehilangan antrean. Worker, konfigurasi, kredensial, SQLite 3, staging dan paket BTFS terpisah. Paket akhir menyusul.

**ID utama** BTFS-001

**Kontrak BTE yang dipakai** BTE-001, BTE-008, BTE-009, BTE-010, BTE-017, BTE-019

**Uji terkait** B02, TF01, TF18

**Prasyarat** [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md), [005 Fondasi desktop](005-root-fondasi-desktop.md), [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md). Catatan BTE, reservasi dan antarmuka desktop menjadi dasar pemulihan sesi dan izin.

**Paralel dan hambatan** Worker BDSM serta salinan lokal BTE dapat berjalan paralel. Versi IPC tidak cocok atau migrasi gagal menahan penulisan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Sesi mandiri worker BTFS | Alur lokal | done |
| 2 | Data dan privasi lokasi BTFS | Alur lokal | done |
| 3 | Rahasia dan riwayat BTFS | Alur lokal | done |

## Alur lokal

### 1. Sesi mandiri worker BTFS · done

Gunakan satu worker Blood Lang per pengguna OS dengan IPC lokal berversi dan login OS atas izin.

**Done when:** Dua peluncuran memakai satu penulis. Pengguna, versi atau bentuk pesan tidak sah ditolak. Tutup UI mengikuti mode latar. Keluar penuh menyimpan progres, berhenti dan menghormati jeda sesudah restart.

- [x] Rancang (spec): `/architect Sesi mandiri worker BTFS` · [0001](../specs/btfs/0001-worker-file.md)
- [x] /develop Sesi mandiri worker BTFS
    - [x] Sambungan dan penolakan IPC (AC-1)
    - [x] Siklus jendela dan login (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Data dan privasi lokasi BTFS · done

Jaga koneksi, navigasi, simulasi, izin, bukti serta riwayat dalam btfs.sqlite. Staging privat hanya dirujuk dari database.

**Done when:** B02 mencakup transaksi singkat, WAL terkendali, foreign keys aktif, synchronous=FULL dan penghentian paksa. Cadangan konsisten mendahului migrasi. Jika migrasi gagal, mutasi berhenti sampai paket dan skema yang kompatibel pulih serta reservasi, staging dan efek eksternal dicocokkan.

- [x] Rancang (spec): `/architect Data dan privasi lokasi BTFS` · [0001](../specs/btfs/0001-worker-file.md)
- [x] /develop Data dan privasi lokasi BTFS
    - [x] Sesi dan ketahanan SQLite (AC-3)
    - [x] Migrasi dan rekonsiliasi (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 3. Rahasia dan riwayat BTFS · done

Pisahkan akses Keychain pengguna, profil, bukti aktif dan objek akhir.

**Done when:** Tanpa penyimpanan aman, hanya sesi sementara atau autentikasi ulang tersedia. Telemetri eksternal mati secara bawaan. Log dan pratinjau ekspor bebas rahasia serta path sensitif. Hapus riwayat mempertahankan objek dan bukti aktif.

- [x] Rancang (spec): `/architect Rahasia dan riwayat BTFS` · [0001](../specs/btfs/0001-worker-file.md)
- [x] /develop Rahasia dan riwayat BTFS
    - [x] Akses per akun dan riwayat privat (AC-5)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

## Bukti penyelesaian

[Worker Blood](../../apps/btfs/main.blood) · [Jendela](../../apps/btfs/window.blood) · [IPC](../../apps/btfs/worker.c) · [Skema](../../apps/btfs/schema.h) · [SQLite](../../apps/btfs/store.c) · [Pemulihan](../../apps/btfs/recovery.c) · [Reservasi](../../apps/btfs/rights.m) · [Akses](../../apps/btfs/access.m)

[Verifikasi](009-btfs-worker-file/development-report.md) · [Review](009-btfs-worker-file/review-report.md) · [Penerimaan](009-btfs-worker-file/test-report.md) · [Laporan akhir](009-btfs-worker-file/final-report.md)

Bukti B02, TF01 dan TF18 mencakup worker lokal. Distribusi dan isolasi paket mengikuti 034 dan 035.
