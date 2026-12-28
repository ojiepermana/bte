# 001 · Kelayakan macOS

**Pemilik** root · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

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
| 1 | Kelayakan Blood pada Apple Silicon | Fondasi | done |
| 2 | Batas integrasi native pada Mac | Fondasi | done |

## Fondasi

### 1. Kelayakan Blood pada Apple Silicon · done

Nilai Blood Lang, Blood UI untuk desktop dan SQLite 3 dengan satu versi toolchain. macOS 15+ adalah usulan mesin pengembangan, batas OS pengguna masih terbuka.

**Done when:** Pada Mac Apple Silicon, dua target desktop dapat dibangun terpisah, membuka jendela dan membaca kembali catatan SQLite 3 lokal milik tiap aplikasi setelah restart. Target tanpa UI dapat berjalan tanpa desktop. Versi lingkungan dan kegagalan dapat ditelusuri.

- [x] Rancang (spec): `/architect Kelayakan Blood pada Apple Silicon` · [0001](../specs/_root/0001-kelayakan-macos/index.md)
- [x] Build it: /develop Kelayakan Blood pada Apple Silicon
  - [x] Dua jendela dan restart SQLite (AC-1, AC-2)
  - [x] Konsumen tanpa UI dan versi (AC-3)
- [x] Verify it: /check verify Kelayakan Blood pada Apple Silicon
- [x] Review it (fresh model): /check review Kelayakan Blood pada Apple Silicon
- [x] Test it: /test Kelayakan Blood pada Apple Silicon
- [x] Document it: /document Kelayakan Blood pada Apple Silicon

### 2. Batas integrasi native pada Mac · done

Kenali batas pemanggilan fungsi native melalui FFI sebelum transfer nyata. Pilihan backend masih terbuka.

**Done when:** Operasi contoh dengan offset di atas 4 GB dapat dibatalkan dan selesai tanpa callback tertinggal. Risiko masa hidup memori, pemeriksaan host, lisensi dan pengemasan tercatat. TLS dan kriptografi bawaan Blood tidak masuk jalur produksi.

- [x] Rancang (spec): `/architect Batas integrasi native pada Mac` · [0001](../specs/_root/0001-kelayakan-macos/index.md)
- [x] Build it: /develop Batas integrasi native pada Mac
  - [x] Pembacaan dan pembatalan (AC-4)
  - [x] Risiko native (AC-5)
- [x] Verify it: /check verify Batas integrasi native pada Mac
- [x] Review it (fresh model): /check review Batas integrasi native pada Mac
- [x] Test it: /test Batas integrasi native pada Mac
- [x] Document it: /document Batas integrasi native pada Mac

## Bukti

[Desktop BDSM](../../apps/bdsm/main.blood) · [Desktop BTFS](../../apps/btfs/main.blood) · [Konsumen](../../apps/probe/main.blood) · [Uji](../../tests/macos/README.md) · [Laporan](001-root-kelayakan-macos/final-report.md)
