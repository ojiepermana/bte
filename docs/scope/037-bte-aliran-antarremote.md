# 037 · Aliran antarremote

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** L karena laju dan bukti offset harus cocok pada dua koneksi.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

BTE dapat mengalirkan isi melalui host tanpa staging penuh. Aktivasi BTFS terpisah dan membutuhkan komputer aktif.

**ID utama** BTE-022

**Kontrak BTE terkait** BTE-002, BTE-006, BTE-010, BTE-011, BTE-014, BTE-018

**Konsumen** BTFS.

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [025 Staging lokal](025-bte-staging-lokal.md). Jalur staging menyediakan pembanding biaya dan pilihan pemulihan bila kesinambungan tak terbukti.

**Paralel dan hambatan** Salin di server tidak menjadi syarat. Putus di salah satu sisi menahan lanjut sampai posisi bersama terbukti.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Streaming dengan buffer terbatas | Lanjutan | done |

## Lanjutan

### 1. Streaming dengan buffer terbatas · done · [spec 0015](../specs/bte/0015-aliran-antarremote.md)

Batasi pembacaan menurut kemampuan penerima dan bedakan lalu lintas masuk dari keluar.

**Done when:** Tujuan lambat menahan pembacaan tanpa pertumbuhan buffer tak terbatas. Setelah putus hanya offset yang dibuktikan kedua sisi boleh dilanjutkan. Jika gagal, tawarkan staging atau mulai baru dengan persetujuan.

- [x] Rancang (spec): `/architect Streaming dengan buffer terbatas`

## Verifikasi lokal

- [x] [Implementasi AC1 sampai AC4](037-bte-aliran-antarremote/development-report.md)
- [x] [Review independen dan perbaikan BUG-001](037-bte-aliran-antarremote/review-report.md)
- [x] [Pengujian dan regresi](037-bte-aliran-antarremote/test-report.md)

[Hasil akhir](037-bte-aliran-antarremote/final-report.md) mencakup inti luring. Aktivasi BTFS tetap di 042 dan kualifikasi layanan berada pada masing-masing adapter.
