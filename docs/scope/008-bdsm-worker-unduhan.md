# 008 · Worker unduhan

**Pemilik** bdsm · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena siklus worker dan pemulihan database harus terisolasi.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat membuka kembali BDSM dan mendapatkan pekerjaan yang sama. Worker, antrean, konfigurasi, kredensial, direktori sementara, SQLite 3 dan distribusi milik BDSM sendiri. Paket final menyusul.

**ID utama** BDSM-001, BDSM-015

**Kontrak BTE yang dipakai** BTE-001, BTE-008, BTE-009, BTE-010, BTE-017, BTE-019

**Uji terkait** B02, AT16, AT17, AT18

**Prasyarat** [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md), [005 Fondasi desktop](005-root-fondasi-desktop.md), [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md). Catatan BTE, komponen desktop dan reservasi diperlukan agar sesi lama dapat dipulihkan tanpa penulis kedua.

**Paralel dan hambatan** Worker BTFS dan salinan lokal BTE dapat berjalan paralel. Migrasi gagal atau IPC tak cocok menahan mutasi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Sesi mandiri worker BDSM | Alur lokal | planned |
| 2 | Data dan privasi unduhan | Alur lokal | planned |
| 3 | Rahasia dan riwayat BDSM | Alur lokal | planned |

## Alur lokal

### 1. Sesi mandiri worker BDSM · planned · needs a decision

Hubungkan desktop ke satu worker Blood Lang per pengguna OS melalui IPC lokal berversi. Login OS hanya memulai worker atas izin.

**Done when:** Peluncuran kedua memakai worker yang sama. Pesan dari pengguna, bentuk atau versi salah ditolak. Tutup UI mengikuti pilihan latar, keluar penuh menyimpan progres dan restart memulihkan jeda manual.

- [ ] Rancang (spec): `/architect Sesi mandiri worker BDSM`

### 2. Data dan privasi unduhan · planned · needs a decision

Jaga Site, akun, segmen, generasi hasil, aturan, rencana dan bukti dalam bdsm.sqlite dengan satu penulis. File kerja tetap privat di disk.

**Done when:** B02 membuktikan transaksi SQLite 3 tetap konsisten setelah penghentian paksa, dengan WAL terkendali, foreign keys aktif, transaksi singkat dan synchronous=FULL. Cadangan konsisten mendahului migrasi. Jika migrasi gagal, mutasi berhenti sampai paket dan skema yang kompatibel pulih serta file, reservasi dan efek eksternal dicocokkan.

- [ ] Rancang (spec): `/architect Data dan privasi unduhan`

### 3. Rahasia dan riwayat BDSM · planned · needs a decision

Pisahkan penghapusan akses, riwayat, bagian kerja dan hasil pengguna.

**Done when:** BDSM hanya mengakses ruang kredensialnya sendiri di Keychain. Jika tak tersedia, gunakan sesi sementara atau login ulang. Telemetri eksternal mati secara bawaan. Pratinjau ekspor dan log bebas rahasia serta URL bertanda tangan. Hapus riwayat mempertahankan file dan bukti aktif.

- [ ] Rancang (spec): `/architect Rahasia dan riwayat BDSM`
