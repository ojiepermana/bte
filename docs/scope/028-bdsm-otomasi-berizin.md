# 028 · Otomasi berizin

**Pemilik** bdsm · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena izin file privat, perubahan aturan dan pemulihan harus diputuskan bersama.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat melihat alasan sebuah file dikirim atau tetap lokal. Riwayat lama tidak ikut otomatis. Tujuan khusus menggantikan aturan dan Tanpa transfer mencegah pengiriman.

**ID utama** BDSM-013

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-004, BTE-005, BTE-011, BTE-016, BTE-017

**Uji terkait** AT04, AT07, AT15

**Prasyarat** [016 Site dan akun](016-bdsm-site-dan-akun.md), [019 Bantuan Chromium](019-bdsm-bantuan-chromium.md), [026 Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md). Identitas Site, asal browser dan pengiriman per tujuan diperlukan untuk menguji izin serta hasil akhir.

**Paralel dan hambatan** Transfer per file BTFS dapat maju sendiri. Konflik mode, retensi atau perubahan akun dan endpoint menunggu keputusan baru.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Pratinjau aturan berurutan | Pengiriman | planned |
| 2 | Izin privat dan keputusan per generasi | Pengiriman | planned |

## Pengiriman

### 1. Pratinjau aturan berurutan · planned · needs a decision

Cocokkan semua atau salah satu dari Site, akun, kategori, ekstensi, ukuran, pola nama, folder, tag dan waktu. Urutan kecil lebih dahulu, berhenti kecuali dipilih lanjut.

**Done when:** Nilai tak diketahui tidak memenuhi syarat terkait. Tujuan ganda digabung sekali. Pratinjau menampilkan aturan terhalang, jadwal, nama aman dalam akar dan dampak lokal. Tanpa kecocokan tidak ada rencana. Perbedaan mode atau retensi mempertahankan lokal.

- [ ] Rancang (spec): `/architect Pratinjau aturan berurutan`

### 2. Izin privat dan keputusan per generasi · planned · needs a decision

Ikat izin eksplisit ke Site, akun dan setiap tujuan. Bekukan versi aturan serta pilihan saat file selesai.

**Done when:** Aturan PDF umum tidak mengirim file privat atau URL bertanda tangan. Akun tak terbukti memerlukan pilihan manual. Pada AT04, sesudah 78 GB dan 22 GB sisanya sah, satu aturan berizin menghasilkan tepat satu rencana meski restart. Perubahan endpoint sesudah offline meminta persetujuan ulang.

- [ ] Rancang (spec): `/architect Izin privat dan keputusan per generasi`
