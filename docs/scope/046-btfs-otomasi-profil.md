# 046 · Otomasi profil

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena waktu, revisi dan kejadian folder dapat saling mengulang.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menjalankan profil berulang dan menangani file lokal yang stabil. Jadwal tidak memberikan izin hapus.

**ID utama** BTFS-021

**Kontrak BTE yang dipakai** BTE-004, BTE-007, BTE-010, BTE-011, BTE-015

**Uji terkait** TF24

**Prasyarat** [031 Antrean dan pemantauan](031-btfs-antrean-dan-pemantauan.md), [032 Profil dan perbandingan](032-btfs-profil-dan-perbandingan.md), [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md). Antrean, profil berversi dan kandidat BTFS memberi izin, waktu dan identitas pekerjaan.

**Paralel dan hambatan** Pengembangan Mirror dapat berjalan terpisah. Profil berubah atau izin kedaluwarsa menunggu tinjauan pengguna.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Jadwal berulang dan ringkasan BTFS | Lanjutan | planned |
| 2 | Pemantau folder dan aturan BTFS | Lanjutan | planned |

## Lanjutan

### 1. Jadwal berulang dan ringkasan BTFS · planned · needs a decision

Pertimbangkan zona, UTC, jaringan dan baterai. Laporkan hasil berhasil, tertunda dan perlu keputusan.

**Done when:** Setelah 72 jam offline hanya jendela sah berikut dijalankan tanpa menumpuk profil. Tanpa izin tindakan berhenti. Bila Mirror tersedia, jadwal hanya menghasilkan simulasi sampai dikonfirmasi.

- [ ] Rancang (spec): `/architect Jadwal berulang dan ringkasan BTFS`

### 2. Pemantau folder dan aturan BTFS · planned · needs a decision

Tunggu file lokal selesai ditulis dan pilih profil berizin menurut lokasi, pola, ekstensi, ukuran, waktu atau tag.

**Done when:** TF24 menghasilkan satu pekerjaan per revisi dan pemicu meski event ganda, hilang atau worker restart. File sementara, staging dan hasil pemicu sendiri tidak menimbulkan siklus.

- [ ] Rancang (spec): `/architect Pemantau folder dan aturan BTFS`
