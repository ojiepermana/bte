# 045 · Mirror satu arah

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena daftar yang salah dapat memicu penghapusan massal.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menyelaraskan satu arah setelah simulasi dan konfirmasi. Hak hapus Mirror terpisah dari Pindahkan. Sinkronisasi dua arah menunggu P2.

**ID utama** BTFS-020

**Kontrak BTE yang dipakai** BTE-002, BTE-004, BTE-006, BTE-012, BTE-013, BTE-014, BTE-017

**Uji terkait** TF21, TF22, TF23

**Prasyarat** [044 Update satu arah](044-btfs-update-satu-arah.md). Update menyediakan langkah salin dan verifikasi sebelum calon penghapusan dinilai.

**Paralel dan hambatan** Jadwal berulang bisa maju terpisah. Hilangnya sumber atau kendali eksklusif langsung menahan tahap hapus.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Simulasi Mirror dan sumber terputus | Lanjutan | planned |
| 2 | Batas dan izin penghapusan Mirror | Lanjutan | planned |
| 3 | Pemulihan Mirror yang terhenti | Lanjutan | planned |

## Lanjutan

### 1. Simulasi Mirror dan sumber terputus · planned · needs a decision

Bedakan sumber kosong terkonfirmasi dari sumber tidak tersedia atau parsial. Periksa dua inventaris lengkap, akar tidak bertumpang tindih, akun, volume dan filter simetris. Simulasi tanpa tulis menampilkan jumlah, byte, path dan opsi pemulihan per kelompok perubahan.

**Done when:** TF21 membatalkan simulasi saat sumber terputus di tengah daftar atau sebelum hapus pertama. Sumber tidak dianggap kosong dan nol permintaan hapus baru dikirim. Sumber sah kosong dengan tujuan berisi juga memblokir pengosongan sesuai usulan TF22.

- [ ] Rancang (spec): `/architect Simulasi Mirror dan sumber terputus`

### 2. Batas dan izin penghapusan Mirror · planned · needs a decision

Tinjau usulan maksimum 100 file sekaligus maksimum 5% jumlah file tujuan dalam cakupan, dibulatkan ke bawah. Konfirmasi mengikat dua snapshot, simulasi, filter, akun, alias dan daftar persis.

**Done when:** Pada TF22, 51 dari 1.000 tertahan tanpa pemecahan otomatis. Penyebut nol melarang hapus. Bahkan 10 dari 1.000 memerlukan persetujuan setiap simulasi. Tidak ada persetujuan permanen atau penghapusan produksi tanpa pengguna.

- [ ] Rancang (spec): `/architect Batas dan izin penghapusan Mirror`

### 3. Pemulihan Mirror yang terhenti · planned

Semua salinan wajib harus terverifikasi sebelum tahap hapus. Periksa ketersediaan dan revisi sumber, ketiadaan item di sumber, versi tujuan serta hak eksklusif sebelum tiap hapus.

**Done when:** TF23 membatalkan izin bila sumber berubah. Perubahan pihak lain setelah verifikasi memerlukan simulasi baru. Putus saat menghapus menghentikan permintaan baru, merekonsiliasi yang sudah dikirim dan menunjukkan hasil parsial. Tanpa jaminan aman hanya Update ditawarkan.

- [ ] Kembangkan: `/develop Pemulihan Mirror yang terhenti`
