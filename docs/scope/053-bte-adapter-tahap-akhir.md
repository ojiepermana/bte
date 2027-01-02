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

## Pengembangan lokal dan kualifikasi akhir

[Spesifikasi 0012](../specs/bte/0012-adapter-p2.md) mengatur pengembangan. Status fitur tetap terbuka, 0/1. Laporan [pengembangan](053-bte-adapter-tahap-akhir/development-report.md), [review](053-bte-adapter-tahap-akhir/review-report.md) dan [uji](053-bte-adapter-tahap-akhir/test-report.md) mencatat hasil lokal. Tidak ada izin produksi yang diwariskan dari pengujian atau dari layanan lain.

| Layanan | AC1, hak penggunaan dan akses minimum yang perlu divalidasi | AC2 dan AC3, identitas dan operasi |
|---|---|---|
| SharePoint Online | [Ketentuan API Microsoft](https://learn.microsoft.com/en-us/legal/microsoft-apis/terms-of-use), REST tanpa SDK. Minta persetujuan [Selected](https://learn.microsoft.com/en-us/graph/permissions-selected-overview) dan grant eksplisit pada folder uji, read lalu write. | [Children](https://learn.microsoft.com/en-us/graph/api/driveitem-list-children), content menurut drive dan item, eTag stabil, [sesi baru](https://learn.microsoft.com/en-us/graph/api/driveitem-createuploadsession) dengan konflik fail. |
| MEGA | [SDK BSD dua klausul](https://github.com/meganz/sdk/blob/master/LICENSE), pertahankan pemberitahuan dan penafian jika didistribusikan. Periksa dependensi, syarat API dan kunci aplikasi sebelum integrasi. Akun uji dengan folder bersama baca, lalu baca tulis terbatas. | [Port SDK](https://github.com/meganz/sdk/blob/master/include/megaapi.h) untuk anak folder, unduh dan unggah. Gunakan handle node, fingerprint dan ukuran. Nama ganda menahan operasi. Tulis hanya di akar eksklusif. Jangan anggap fingerprint bukti isi. |
| OpenStack Swift | [API Object Storage](https://docs.openstack.org/api-ref/object-store/) melalui HTTP tanpa distribusi server atau SDK. Periksa kontrak operator. Token terbatas pada proyek uji dan [ACL container](https://docs.openstack.org/swift/latest/overview_acl.html) baca lalu tulis. | Daftar JSON, GET kondisional dan PUT If-None-Match untuk objek biasa. Ikat nama, hash dan last_modified. Kecualikan manifest. |
| Box | [Ketentuan Box](https://www.box.com/legal/termsofservice/) dan hak Platform sesuai paket. REST tanpa SDK. [Akses aplikasi](https://developer.box.com/guides/security) terbatas ke folder kolaborasi uji dengan baca lalu baca tulis. | Daftar folder, content menurut ID dan file_version, [unggah langsung](https://developer.box.com/guides/uploads/direct/file) dengan attributes sebelum file. Hindari endpoint versi baru. |

### Gerbang per AC untuk masing masing layanan

| AC | Bukti yang wajib lokal | Kualifikasi akhir yang masih terbuka |
|---|---|---|
| AC1 | Tolak aksi tanpa hak, profil berubah dan tujuan eksternal. Tinjau sumber resmi di atas. | Dengan persetujuan pemilik tenant dan hak penggunaan tertulis, uji grant minimum, cabut lalu perbarui. Untuk MEGA validasi build SDK bertanda versi, dependensi dan kunci aplikasi. |
| AC2 | Daftar, baca fixture biner, halaman terputus dan perubahan revisi. | Dalam sandbox layanan terkait, buat dua halaman, baca versi terpilih termasuk pengalihan resmi atau callback SDK, ubah revisi saat baca dan pastikan hasil tertahan. |
| AC3 | Tulis bersyarat, bandingkan SHA256 penuh dan uji konflik serta korupsi. | Dengan persetujuan biaya baca balik dan nama unik, uji bentrok serentak, periksa isi, ID, riwayat versi dan sisa objek. Tahan tulis bila eksklusivitas tidak terbukti. |
| AC4 | Putus proses dan balasan, batalkan, pulihkan dua kali, hitung efek dan cek isolasi. | Putus respons akhir di sandbox, kedaluwarsakan sesi, mulai ulang dua kali. Konfirmasi lewat riwayat layanan bahwa tidak ada versi tambahan. Periksa efek tak pasti bersama operator sebelum membersihkan fixture. |

Kualifikasi membutuhkan konektor layanan yang diaudit dan kredensial sandbox terpisah. Belum ada bukti akun nyata, izin distribusi paket akhir atau persetujuan biaya. Jangan aktifkan layanan dari hasil lokal.
