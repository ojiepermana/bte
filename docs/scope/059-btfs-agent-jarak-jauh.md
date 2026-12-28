# 059 · Agent jarak jauh

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena agent mengambil alih akses dan eksekusi dari komputer pengguna.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat mematikan laptop sesudah agent terbukti menerima pekerjaan yang mandiri. Pekerjaan lokal tetap memerlukan komputer aktif.

**ID utama** BTFS-027

**Kontrak BTE yang dipakai** BTE-001, BTE-004, BTE-005, BTE-007, BTE-010, BTE-019, BTE-024

**Uji terkait** TF27

**Prasyarat** [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md), [052 Eksekutor tanpa UI](052-bte-eksekutor-tanpa-ui.md). Paket BTFS dan kontrak konsumen tanpa UI menentukan kapan eksekutor berpindah secara sah.

**Paralel dan hambatan** Kualifikasi provider P2 bisa maju sendiri. Identitas tidak sah atau lokasi yang hanya tersedia di laptop menahan pengalihan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Akses mandiri agent BTFS | Lanjutan | planned |
| 2 | Penerimaan dan pemulihan pekerjaan agent | Lanjutan | planned |

## Lanjutan

### 1. Akses mandiri agent BTFS · planned · needs a decision

Batasi pendaftaran, kanal terautentikasi, izin, kredensial, pencabutan akses dan riwayat per lokasi.

**Done when:** Agent yang disetujui hanya mengakses lokasi berizin lewat kredensial sendiri. Tidak ada salinan Keychain laptop. Pencabutan akses dapat diperiksa dan pekerjaan tanpa akses mandiri ditahan.

- [ ] Rancang (spec): `/architect Akses mandiri agent BTFS`

### 2. Penerimaan dan pemulihan pekerjaan agent · planned · needs a decision

Bedakan balasan hilang dari penerimaan persisten. Tampilkan kontak terakhir dan pembatalan yang belum dikonfirmasi.

**Done when:** TF27 membekukan eksekusi lokal ketika balasan hilang dan mencari ID sama. Setelah ID agent dan pekerjaan terbukti persisten, satu eksekutor mandiri melanjutkan meski laptop mati. Riwayat pulih setelah tersambung tanpa pengambilalihan lokal.

- [ ] Rancang (spec): `/architect Penerimaan dan pemulihan pekerjaan agent`
