# 001 · Kelayakan macOS

**Pemilik** root · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena tiga teknologi perlu bekerja pada mesin yang sama.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat menilai apakah satu workspace Blood bisa menghasilkan dua desktop terpisah dan konsumen tanpa UI. Bukti awal hanya menyangkut kelayakan. Paket akhir dan kelulusan B01 sampai B05 masih menunggu.

**Tanggung jawab** Bukti awal bagian 8 BTE untuk kedua target desktop dan library.

**Batas bersama** BTE tanpa UI. BDSM dan BTFS memiliki host terpisah.

**Prasyarat** Tidak ada. PRD cukup untuk memulai penentuan bukti.

**Paralel dan hambatan** Pemeriksaan tampilan dan batas integrasi native bisa berjalan bersama setelah workspace dapat dibangun. Kegagalan berulang pada Mac acuan menahan jalur terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Kelayakan Blood pada Apple Silicon | Fondasi | planned |
| 2 | Batas integrasi native pada Mac | Fondasi | planned |

## Fondasi

### 1. Kelayakan Blood pada Apple Silicon · planned · needs a decision

Nilai Blood Lang, Blood UI untuk desktop dan SQLite 3 dengan satu versi toolchain. macOS 15+ adalah usulan mesin pengembangan, batas OS pengguna masih terbuka.

**Done when:** Pada Mac Apple Silicon, dua target desktop dapat dibangun terpisah, membuka jendela dan membaca kembali catatan SQLite 3 lokal milik tiap aplikasi setelah restart. Target tanpa UI dapat berjalan tanpa desktop. Versi lingkungan dan kegagalan dapat ditelusuri.

- [ ] Rancang (spec): `/architect Kelayakan Blood pada Apple Silicon`

### 2. Batas integrasi native pada Mac · planned · needs a decision

Kenali batas pemanggilan fungsi native melalui FFI sebelum transfer nyata. Pilihan backend masih terbuka.

**Done when:** Operasi contoh dengan offset di atas 4 GB dapat dibatalkan dan selesai tanpa callback tertinggal. Risiko masa hidup memori, pemeriksaan host, lisensi dan pengemasan tercatat. TLS dan kriptografi bawaan Blood tidak masuk jalur produksi.

- [ ] Rancang (spec): `/architect Batas integrasi native pada Mac`
