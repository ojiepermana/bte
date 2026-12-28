# 011 · Salin antarpanel

**Pemilik** btfs · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** M karena arah dan dampak harus dapat dibuktikan dari dua panel nyata.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat memilih satu file lokal, melihat dampak, menyalin ke panel lain dan melihat hasil dari worker. Dua akun remote dan staging menunggu adapter.

**ID utama** BTFS-002, BTFS-008

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-004, BTE-005, BTE-006, BTE-012, BTE-014, BTE-017, BTE-018

**Uji terkait** TF02, TF05, TF07, TF08

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [009 Worker file](009-btfs-worker-file.md). Salinan lokal BTE memberi bukti hasil. Worker BTFS menyimpan pilihan dan pekerjaan tanpa mesin salin di UI.

**Paralel dan hambatan** Unduhan pertama BDSM bisa berjalan bersamaan. Alias sumber, ruang kurang atau pratinjau usang menahan eksekusi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Dua panel dan arah pilihan | Alur lokal | done |
| 2 | Simulasi dan salinan lokal BTFS | Alur lokal | done |

## Alur lokal

### 1. Dua panel dan arah pilihan · done

Simpan tab, posisi, filter, urutan, pilihan, riwayat navigasi, bookmark dan pasangan favorit pada panel yang bisa ditukar.

**Done when:** Arah mengikuti panel aktif. Setelah tukar dan buka ulang, keadaan pulih tanpa transfer. Menutup tab tidak membatalkan pekerjaan. Seret dan keyboard membuka pratinjau Salin yang sama.

- [x] Rancang (spec): `/architect Dua panel dan arah pilihan` · [0002](../specs/btfs/0002-salin-antarpanel.md)
- [x] /develop Dua panel dan arah pilihan
    - [x] Navigasi dan arah (AC-1)
    - [x] Masukan dan siklus tab (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Simulasi dan salinan lokal BTFS · done

Pengguna dapat memeriksa akun, arah, jumlah, byte, metode, kebutuhan ruang, nama, izin, biaya dan syarat pemulihan sebelum konfirmasi.

**Done when:** Simulasi tidak menulis. Nilai tak diketahui terlihat. Perubahan material meminta tinjauan baru. Setelah disetujui, satu salinan lokal cocok, sumber tetap utuh dan laci menampilkan hasil per file serta tujuan.

- [x] Rancang (spec): `/architect Simulasi dan salinan lokal BTFS` · [0002](../specs/btfs/0002-salin-antarpanel.md)
- [x] /develop Simulasi dan salinan lokal BTFS
    - [x] Simulasi dan konfirmasi (AC-3)
    - [x] Publikasi dan laci (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

[Kode](../../apps/btfs/) · [Verifikasi](011-btfs-salin-antarpanel/development-report.md) · [Review](011-btfs-salin-antarpanel/review-report.md) · [Uji](011-btfs-salin-antarpanel/test-report.md) · [Laporan](011-btfs-salin-antarpanel/final-report.md)
