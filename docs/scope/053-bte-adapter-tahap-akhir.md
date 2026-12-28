# 053 · Adapter tahap akhir

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena persyaratan akses dan pemulihan berbeda untuk tiap layanan.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Konsumen dapat memilih adapter P2 secara independen. Dukungan agent tidak menjadi syarat aktivasi layanan.

**Tanggung jawab** Perluasan adapter BTE-024. Pemilik ID di [052 Eksekutor tanpa UI](052-bte-eksekutor-tanpa-ui.md).

**Kontrak BTE terkait** BTE-003, BTE-006, BTE-010, BTE-013, BTE-014, BTE-019, BTE-024

**Konsumen** BTFS dan BDSM sesuai layanan dan prioritas produk.

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md). Bukti lokal, kendali dan rekonsiliasi menetapkan perilaku minimum. Matriks P1 hanya menjadi rujukan. Kelulusan adapter P1 tidak menjadi syarat.

**Paralel dan hambatan** Layanan dapat dinilai terpisah. Ketidakjelasan SDK, lisensi atau izin menahan layanan bersangkutan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Adapter SharePoint, MEGA, Swift dan Box | Lanjutan | planned |

## Lanjutan

### 1. Adapter SharePoint, MEGA, Swift dan Box · planned · needs a decision

Nilai hak penggunaan, arah operasi, identitas revisi dan bukti isi untuk setiap layanan termasuk OpenStack Swift.

**Done when:** Setiap adapter menunjukkan bukti lisensi, akses minimum, daftar, baca, tulis, gangguan dan pemulihan sesuai kemampuan. Kegagalan satu adapter tidak mengaktifkan klaim pada adapter lain.

- [ ] Rancang (spec): `/architect Adapter SharePoint, MEGA, Swift dan Box`
