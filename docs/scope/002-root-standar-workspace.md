# 002 · Standar workspace

**Pemilik** root · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** S karena berlaku pada fondasi kecil yang sudah bisa dijalankan.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang memiliki pemeriksaan yang konsisten untuk perubahan library dan kedua aplikasi. Cakupan ini belum menilai kelayakan rilis.

**Tanggung jawab** Konvensi workspace, bagian 2 BTE. Tidak ada ID uji khusus.

**Batas bersama** BTE tanpa UI. BDSM dan BTFS memiliki host terpisah.

**Prasyarat** [001 Kelayakan macOS](001-root-kelayakan-macos.md). Konvensi perlu mengikuti workspace nyata dan versi Blood yang terbukti dapat digunakan.

**Paralel dan hambatan** Pemeriksaan tiap target bisa berjalan terpisah. Ketidakmampuan mengulangi hasil dari salinan bersih menahan pemakaian bersama.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Standar kerja monorepo Blood | Fondasi | in-progress |

## Fondasi

### 1. Standar kerja monorepo Blood · in-progress

Selaraskan standar kode dan pemeriksaan perubahan bersama berdasarkan target awal. Pilihan alat tetap terbuka.

**Done when:** Dari salinan bersih, pemeriksaan yang disepakati memberi hasil konsisten, menunjukkan target yang gagal dan tetap memungkinkan pemeriksaan library tanpa UI.

- [x] Tinjau standar: `/audit`

[Standar dan kriteria](../specs/_root/0002-standar-workspace.md)
