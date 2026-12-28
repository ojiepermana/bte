# 010 · Unduhan pertama

**Pemilik** bdsm · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena penerimaan URL dan publikasi harus selamat dari crash.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat mengunduh satu URL publik sampai file lokal final dan membukanya dari riwayat. Jalur awal memakai satu aliran dan pilihan Tanpa transfer. Segmentasi, Site serta pengiriman menyusul.

**ID utama** BDSM-003, BDSM-007

**Kontrak BTE yang dipakai** BTE-002, BTE-004, BTE-012, BTE-014, BTE-017

**Uji terkait** AT02, AT04, AT05, AT11, AT16

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [008 Worker unduhan](008-bdsm-worker-unduhan.md). Worker menyimpan pekerjaan nyata. Bukti lokal dan perlindungan nama BTE menjaga batas serah terima. HTTP tetap milik BDSM.

**Paralel dan hambatan** Salin antarpanel BTFS dapat maju sendiri. Respons tidak lengkap, ruang kurang atau slot berubah menahan publikasi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Pratinjau URL dan unduhan lokal | Alur lokal | planned |
| 2 | Publikasi satu generasi unduhan | Alur lokal | planned |

## Alur lokal

### 1. Pratinjau URL dan unduhan lokal · planned · needs a decision

Tinjau sumber HTTP atau HTTPS, nama, akun bila ada, ukuran, folder, kategori, tag, prioritas, waktu dan pilihan transfer setiap file.

**Done when:** Dari tiga URL dengan satu salah, dua kandidat tetap dapat dipilih. Duplikat meminta keputusan. HTTP tanpa perlindungan mendapat peringatan. Sertifikat tidak sah ditolak dan kredensial tidak diteruskan ke origin berbeda. Satu URL sah menghasilkan byte nyata di file kerja dan status di desktop.

- [ ] Rancang (spec): `/architect Pratinjau URL dan unduhan lokal`

### 2. Publikasi satu generasi unduhan · planned · needs a decision

Hanya file lokal lengkap yang boleh melewati batas BTE. Pertahankan reservasi dari file kerja sampai evaluasi pilihan transfer.

**Done when:** Cakupan rentang, ukuran yang diketahui, checksum resmi bila ada dan sidik lokal diperiksa. Segmen hilang atau isi salah menghasilkan nol rencana. Crash sesudah rename menghasilkan satu evaluasi per generasi, termasuk tanpa transfer. File lama tetap utuh, asal OS ditandai bila tersedia dan hasil tidak dijalankan otomatis.

- [ ] Rancang (spec): `/architect Publikasi satu generasi unduhan`
