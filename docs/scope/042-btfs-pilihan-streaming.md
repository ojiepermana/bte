# 042 · Pilihan streaming

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena kegagalan jalur perlu persetujuan pemulihan tersendiri.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat memilih streaming antarremote di BTFS dengan biaya dan batas yang jelas. Metode ini tidak menjanjikan eksekusi saat laptop mati.

**ID utama** BTFS-018

**Kontrak BTE yang dipakai** BTE-006, BTE-010, BTE-014, BTE-022

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md), [037 Aliran antarremote](037-bte-aliran-antarremote.md). Kandidat BTFS dan aliran BTE memberikan estimasi serta kemampuan melanjutkan kedua sisi.

**Paralel dan hambatan** Salin di server dapat maju terpisah. Tidak ada lanjut otomatis bila posisi bersama hilang.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Pratinjau streaming BTFS | Lanjutan | planned |

## Lanjutan

### 1. Pratinjau streaming BTFS · planned

Bandingkan kebutuhan disk, sekitar dua kali ukuran file melalui host, koneksi dan risiko putus dengan staging.

**Done when:** Tujuan lambat memperlambat baca tanpa melampaui batas. Putus dengan offset tidak cocok menahan pekerjaan. Peralihan ke staging atau mulai baru meminta persetujuan biaya.

- [ ] Kembangkan: `/develop Pratinjau streaming BTFS`
