# 056 · Pemantau folder

**Pemilik** bdsm · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena pemicu dapat berulang ketika file masih berubah.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna BDSM dapat memilih folder sebagai pemicu pengiriman. Cakupan ini tidak mengaktifkan sinkronisasi dua arah.

**Tanggung jawab** Pemantauan untuk BDSM-019. Pemilik ID di [054 Transfer antarperangkat](054-bdsm-transfer-antarperangkat.md).

**Kontrak BTE yang dipakai** BTE-002, BTE-004, BTE-017, BTE-019

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [028 Otomasi berizin](028-bdsm-otomasi-berizin.md), [033 Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md). Evaluasi aturan per generasi dan paket mandiri menyediakan batas izin dan identitas yang perlu dijaga.

**Paralel dan hambatan** Transfer antarperangkat bisa maju sendiri. Aktivasi menunggu keputusan mengenai file stabil, izin folder dan pemicu berulang.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Pemantauan folder hasil BDSM | Lanjutan | planned |

## Lanjutan

### 1. Pemantauan folder hasil BDSM · planned · needs a decision

Bedakan file yang siap dievaluasi dari hasil sementara dan notifikasi perubahan berulang.

**Done when:** Satu revisi stabil yang diizinkan menghasilkan paling banyak satu keputusan meski event berulang atau proses pulih. File parsial dan asal tanpa izin tidak terkirim otomatis.

- [ ] Rancang (spec): `/architect Pemantauan folder hasil BDSM`
