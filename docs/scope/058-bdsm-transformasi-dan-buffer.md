# 058 · Transformasi dan buffer

**Pemilik** bdsm · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena hasil transformasi dapat berbeda identitas dari sumber.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat menilai kompresi, enkripsi sisi klien dan usulan pengiriman dengan penyimpanan lokal terbatas. Batas file lokal final P0 tetap berlaku sampai usulan lain disetujui dan terbukti.

**Tanggung jawab** Transformasi dan pengiriman untuk BDSM-019. Pemilik ID di [054 Transfer antarperangkat](054-bdsm-transfer-antarperangkat.md).

**Kontrak BTE yang dipakai** BTE-002, BTE-004, BTE-010, BTE-013, BTE-014, BTE-016, BTE-019

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [026 Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md), [033 Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md). Bukti pengiriman dan paket P0 menjadi pembanding untuk identitas, pemulihan serta keputusan sumber.

**Paralel dan hambatan** Pemantau folder dan tujuan baru dapat maju sendiri. Tanpa bukti identitas, pemulihan atau pengelolaan kunci, jalur baru nonaktif.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Identitas hasil kompresi dan enkripsi | Lanjutan | planned |
| 2 | Pengiriman dengan buffer lokal terbatas | Lanjutan | planned |

## Lanjutan

### 1. Identitas hasil kompresi dan enkripsi · planned · needs a decision

Bedakan sumber dan hasil transformasi dalam persetujuan, verifikasi dan pemulihan. Keputusan kunci tetap terbuka.

**Done when:** Kompresi maupun enkripsi yang diaktifkan memiliki hasil teridentifikasi dan dapat diverifikasi serta dipulihkan. Kehilangan akses atau kegagalan transformasi tidak mengizinkan pembersihan sumber.

- [ ] Rancang (spec): `/architect Identitas hasil kompresi dan enkripsi`

### 2. Pengiriman dengan buffer lokal terbatas · planned · needs a decision

Nilai perubahan batas serah terima hanya bila penggunaan ruang, urutan bukti dan risiko gangguan dapat dijelaskan.

**Done when:** Batas ruang terukur. Gangguan sebelum dan sesudah publikasi tidak mencampur revisi, menggandakan hasil atau menghapus sumber tanpa bukti. Tanpa jaminan setara, jalur file final tetap digunakan.

- [ ] Rancang (spec): `/architect Pengiriman dengan buffer lokal terbatas`
