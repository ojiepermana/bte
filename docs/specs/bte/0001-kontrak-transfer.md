# 0001. Kontrak transfer per revisi

**Status**: Proposed
**Date**: 2026-12-28
**Scope**: [003](../../scope/003-bte-kontrak-transfer.md)

## Summary

Host dapat menilai rute tanpa menulis lalu mengikat satu rencana untuk satu revisi. Hasil ini belum mengakui pekerjaan persisten.

## Context

Kedua produk merakit worker sendiri. Nama bisa berubah atau menunjuk file yang sama. Aturan dapat berubah sesudah persetujuan.

## Requirements

* **AC-1** Konsumen tanpa UI memilih konfigurasi adapter sendiri. Versi inti, adapter, IPC dan reservasi terlihat. Versi yang tidak didukung menahan penggunaan.
* **AC-2** Tolak alias, bukti kosong dan lanjut pada revisi atau isi pengganti walau ukuran sama. Perubahan lingkungan atau profil memerlukan izin baru.
* **AC-3** Simulasi murni merinci arah, metode, byte masuk dan keluar, ruang, koneksi, batas, konflik serta alasan. Bedakan nol dan nilai tak diketahui. Tahan bila hak atau ruang wajib belum terbukti.
* **AC-4** Bekukan seluruh permintaan sah dengan tujuan unik. Replay identik mengembalikan ID lama. Tolak perubahan muatan untuk ID sama. Perubahan aturan tidak mengubah salinan.

## Options considered

1. Host mengirim nilai bukti ke fungsi murni. Mudah diuji luring, tetapi host harus menjaga pemetaan ID.
2. Inti membaca langsung dari filesystem. Lebih sedikit masukan untuk host lokal, tetapi inti membutuhkan akses OS dan tidak mencakup objek remote.

## Decision

Pilih nilai Blood tanpa kapabilitas. Worker tepercaya memasok referensi stabil nonnol tanpa rahasia dan menyerialkan pembekuan. Tidak ada SDK, variabel lingkungan atau tabel baru.

## Rationale

Membandingkan path saja meloloskan alias. Salinan nilai menjaga keputusan lama meski aturan terbaru berubah. Memakai ID permintaan sebagai ID rencana dalam namespace host menghindari generator kedua.

## Feature design

| Nilai | Kunci dan hubungan | Sumber |
|---|---|---|
| Host | Konfigurasi adapter aktif dan empat versi | Host memilih adapter, library mengumumkan versi yang didukung |
| Sumber | Satu per permintaan | Adapter memberi lokasi, akun, path atau key, jenis, ID objek kanonik, revisi, bukti isi dan ukuran opsional |
| Tujuan | Satu atau lebih per sumber | Host memberi profil berversi, akun, endpoint, volume, akar, nama final, prasyarat dan identitas objek bila ada |
| Bukti | Satu konteks per rute | Adapter mengikat izin baca dan tulis, waktu uji serta batas pada lingkungan yang diperiksa. Worker memberi waktu sekarang dan ruang tersedia |
| Rencana | Muatan berbeda untuk kunci permintaan yang sama ditolak | Host memberi ID, grup, mode, retensi, jadwal, izin, versi aturan dan metode per tujuan |

### Value sourcing

* Pemeriksaan versi menerima konfigurasi host. Setiap perubahan arti menaikkan mayor terkait. Worker lama berhenti, host mencadangkan data, memigrasikan salinan dengan pemetaan eksplisit dan menguji sebelum aktivasi. Tanpa pemetaan, tahan dan pulihkan paket beserta data lama.
* Pemeriksaan lanjut membandingkan snapshot sumber dengan pengamatan baru. ID kanonik berlaku lintas alias. Untuk tujuan baru, adapter menjamin nama kanonik dalam induk dan ketiadaan objek. Objek yang sudah ada menimbulkan konflik. Tolak tujuan berulang.
* Pratinjau memakai sisi lokal atau remote dari kedua lokasi. Lokal ke lokal perlu ruang ukuran file S, tanpa jaringan. Satu sisi remote berarti S lewat jaringan sesuai arah. Dua sisi remote perlu staging privat S ditambah margin host dan S di tiap arah. Jumlahkan kebutuhan tujuan serentak tanpa berbagi staging. Tahan jika melebihi batas, bukti dari masa depan, ruang kurang, atau penjumlahan meluap.
* Pembekuan memeriksa rute baru dahulu sebelum menerima salinan. Untuk replay, worker memasok rencana lama berdasarkan ID dan membandingkan semua nilai permintaan, terpisah dari kondisi sesaat. Replay tidak mengizinkan eksekusi. Eksekusi kelak memeriksa ulang bukti. Penolakan tidak mengubah rencana.

### Aturan pemeriksaan

Versi mayor 1 berlaku pada keempat komponen. Konfigurasi tanpa adapter ditolak. Adapter menyuplai ID ruang penyimpanan, induk dan nama kanonik lintas profil. Status objek membedakan belum diketahui, absen dan hadir. Bukti memuat konteks lengkap kedua sisi, ID izin, waktu uji dan akhir berlaku eksklusif dari host. Perubahan konteks meminta pemeriksaan dan izin baru.

Host menyediakan daftar kapasitas per ID ruang unik, termasuk disk staging privat jika diperlukan, serta batas koneksi serentak. Setiap sisi remote memakai satu koneksi secara konservatif. Tujuan memakai S dari kuotanya termasuk yang remote. Jumlahkan semua klaim pada ruang yang sama. Ukuran atau kapasitas wajib yang tidak diketahui menahan pembekuan. Batas ukuran per rute berasal dari adapter. Hanya metode langsung untuk paling banyak satu sisi remote dan staging untuk dua sisi remote yang sah.

Urutan tujuan adalah bagian dari muatan. Simpan bukti yang dipilih bersama rencana, pisahkan waktu sekarang, kapasitas dan batas koneksi sesaat. Satu rute gagal membatalkan seluruh pembekuan baru. Uji dua klaim 60 pada kapasitas 100 dan replay saat kapasitas berubah.

## Build plan

1. [ ] Jalankan satu pilihan adapter di probe sampai versi dapat diperiksa (AC-1).
2. [ ] Uji alias nyata, perubahan bukti dan rute dengan biaya diketahui serta tidak diketahui (AC-2, AC-3).
3. [ ] Uji pembekuan banyak tujuan, konflik, replay dan perubahan aturan lewat API publik (AC-4).

## Consequences

Host bertanggung jawab atas identitas kanonik dan indeks permintaan. Simulasi konservatif dapat menahan rute hingga bukti tersedia. Pemulihan versi ini cukup dengan mengembalikan library dan probe bersama.

## Follow-up

004 menyimpan rencana sebelum pengakuan. 006 mengurus reservasi. Kandidat paket diperlukan untuk B05 dan TF01.
