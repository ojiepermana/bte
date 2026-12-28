# 030 · Jendela dan notifikasi

**Pemilik** bdsm · **Fase** Desktop · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena satu jendela menggabungkan beberapa status yang bergerak.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat menemukan unduhan bermasalah dan tindakan lanjut dari jendela ringkas. Ambang beban penuh diperiksa pada kandidat rilis.

**ID utama** BDSM-002

**Kontrak BTE yang dipakai** BTE-008, BTE-009, BTE-019

**Uji terkait** B01, AT01, AT09, AT12, AT17, AT18

**Prasyarat** [019 Bantuan Chromium](019-bdsm-bantuan-chromium.md), [026 Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md), [028 Otomasi berizin](028-bdsm-otomasi-berizin.md). Browser, aturan dan pengiriman menyediakan kejadian nyata untuk daftar, filter serta notifikasi.

**Paralel dan hambatan** Laci antrean BTFS dapat berjalan terpisah. Kendala aksesibilitas atau pemberitahuan yang membuka item keliru menahan penerimaan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Jendela ringkas BDSM | Desktop | planned |
| 2 | Aktivitas dan notifikasi unduhan | Desktop | planned |

## Desktop

### 1. Jendela ringkas BDSM · planned · needs a decision

Pertahankan navigasi lipat, kelompok Unduhan, Transfer, Kategori, Site, Tujuan dan Otomasi, Pengaturan di bawah, detail sebaris serta footer sesuai bagian 4 PRD.

**Done when:** Pada tiga unduhan dan 100.000 riwayat, header simetris, ikon sejajar dan tanpa garis di atas Pengaturan. Inset 10 sampai 12 pt, radius 14 sampai 18 pt, baris awal 32 sampai 36 pt serta teks 13 pt dapat diperbesar. Kedua tema mendukung keyboard dan pembaca layar.

- [ ] Rancang (spec): `/architect Jendela ringkas BDSM`

### 2. Aktivitas dan notifikasi unduhan · planned

Bedakan masuk dan keluar dengan panah, teks dan grafik 60 detik. Hubungkan kesalahan ke tindakan serta lokasi yang dapat dibuka.

**Done when:** Grafik memakai 120 sampel dan berhenti saat tersembunyi. Ukuran tak diketahui dihitung terpisah. Footer sesuai filter. Notifikasi berizin menggabungkan kejadian tanpa detail privat dan membuka baris yang tepat, termasuk tujuan terverifikasi setelah pindah.

- [ ] Kembangkan: `/develop Aktivitas dan notifikasi unduhan`
