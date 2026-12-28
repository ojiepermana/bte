# 061 · CLI pengguna

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena kebijakan desktop perlu diterapkan tanpa dialog.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menjalankan operasi BTFS dari CLI sebagai klien worker. CLI tidak memiliki mesin transfer atau kebijakan izin sendiri.

**ID utama** BTFS-026

**Kontrak BTE yang dipakai** BTE-004, BTE-006, BTE-007, BTE-008, BTE-009, BTE-019

**Uji terkait** TF26

**Prasyarat** [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md), [045 Mirror satu arah](045-btfs-mirror-satu-arah.md), [055 Sinkronisasi dua arah](055-btfs-sinkronisasi-dua-arah.md), [059 Agent jarak jauh](059-btfs-agent-jarak-jauh.md). Kandidat BTFS, Mirror, sinkronisasi dan agent memberikan cakupan perintah penuh untuk pembuktian paritas.

**Paralel dan hambatan** Keluaran untuk operasi yang telah tersedia dapat dinilai terpisah. Persetujuan yang belum terpenuhi menahan mutasi noninteraktif.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | CLI BTFS dengan izin setara | Lanjutan | planned |

## Lanjutan

### 1. CLI BTFS dengan izin setara · planned · needs a decision

Tawarkan copy, move, sync, mirror, verify, profile dan agent lewat worker pengguna yang sama dengan simulasi serta ID permintaan yang dapat diulang.

**Done when:** TF26 menolak operasi produksi tanpa izin dalam mode noninteraktif tanpa mutasi. Keluaran manusia dan terstruktur menyebut ID, status, kegagalan parsial dan kode keluar yang berbeda. Rahasia tidak muncul dalam argumen proses.

- [ ] Rancang (spec): `/architect CLI BTFS dengan izin setara`
