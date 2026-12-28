# 0005. Izin memulai giliran per tujuan

**Date**: 2026-12-28
**Status**: Proposed

## Summary

Anda dapat menjeda atau membatalkan pekerjaan tanpa kehilangan hasil yang sudah terbit. Setelah restart, worker memeriksa bukti sebelum mengambil giliran baru.

## Context

Scope 012 menambah satu keputusan bersama pada jurnal 0002 di packages/bte. Setiap kali host akan memulai kerja, perintah, jadwal dan retry harus sepakat. Produk tetap memilih kebijakan dan menjalankan I/O.

## Requirements

* AC-1 (BTE-007). Delapan perintah memeriksa hak, lingkup dan versi. Duplikasi berdampak sekali. Perintah basi mengembalikan keadaan sekarang. Jeda bertahan dan batal menolak lanjut.
* AC-2 (BTE-015). Batal dan veto hapus sumber tersimpan bersama. Setelah restart, bukti terbit dipertahankan, bukti absen menutup pembatalan dan hasil meragukan ditahan. Hanya bagian sendiri boleh dibersihkan.
* AC-3 (BTE-011). Prioritas tinggi lalu FIFO, dengan giliran terjamin bagi yang lama. Setelah 72 jam luring hanya pekerjaan sah di jendela berikutnya berjalan sekali. Penutupan menghentikan kerja di batas aman.
* AC-4 (BTE-011). Paralelisme dan byte per arah mematuhi empat batas sekaligus, termasuk staging dan baca balik.
* AC-5 (BTE-009). Lima retry otomatis maksimum, jeda meningkat dengan variasi dan batas server, paralelisme turun saat dibatasi. Syarat belum pulih tidak memakai kuota. Revisi berbeda meminta rencana baru.

## Options considered

Antrean memori sederhana tetapi kehilangan veto setelah restart. Mesin SQL bersama memudahkan penguncian tetapi mengikat inti ke skema. Fungsi Blood dengan jurnal host membutuhkan transaksi disiplin tetapi dapat diputar ulang di kedua produk.

## Decision

Pilih fungsi Blood dan transaksi host. **Implementation skills**: tidak ada tambahan.

## Rationale

Satu penulis dapat menguji versi dan menyimpan seluruh akibat sebelum memberi izin I/O. Host memasok jam dan bukti sehingga restart dapat diuji tanpa menunggu tiga hari.

## Feature design

| Entitas | Kunci dan hubungan | Nilai wajib kecuali disebut opsional |
|---|---|---|
| Kendali | Satu per Binding 0002 | Grup, generasi, versi, fase, prioritas, jeda, veto, batal, jumlah retry, tenggat UTC milidetik dan kejadian terakhir (nol bila kosong) |
| Perintah | Banyak per pekerjaan, ID unik selama umur pekerjaan | Muatan tetap termasuk lingkup, aksi, versi dan nilai prioritas. Simpan bersama hasil dalam jurnal privat |
| Jendela | Banyak per jadwal Plan | Referensi zona pilihan, nomor kalender naik per jadwal, awal dan akhir UTC. Host memetakan malam lintas tanggal dan jam berulang ke satu kejadian |
| Anggaran | Banyak pekerjaan berbagi penghitung | Host memasok penggunaan dan batas tiap aplikasi, host, tujuan dan pekerjaan, terpisah per arah dan detik |

| API Blood | Masukan dan sumber | Hasil, hak dan kegagalan |
|---|---|---|
| Perintah | ID, target grup atau tujuan, aksi, versi dari pemanggil. Host mengesahkan tindakan dan biaya | Periksa hak dahulu, lalu replay identik atau tolak benturan ID, lalu versi. Kembalikan status dan snapshot. Host menerapkan grup dalam satu transaksi dengan versi tiap anggota, melewati sukses terdahulu |
| Giliran | Kandidat sah, urutan masuk dan nomor giliran persisten dari host | Pilih tertinggi lalu tertua, setiap giliran keempat pilih tertua yang layak. Pindahkan pekerjaan yang dilayani ke belakang saat masuk ulang |
| Mulai | Waktu, jendela aktif [awal, akhir), revisi, hak, ruang, kunci dan kemampuan diperiksa ulang oleh host | Antre menjadi aktif hanya lewat pemeriksaan ini. Simpan nomor kejadian saat mulai. Tolak nomor lama. Lanjut checkpoint dan retry meneruskan eksekusi yang sama |
| Kuota | Arah tahap, penghitung dan batas u64 dari host | Minimum sisa setelah penggunaan, nol memblokir. Pesan slot dan byte secara atomik sebelum kerja, hentikan bagian baru saat jendela tutup |
| Hasil | Niat dan bukti dari adapter, versi dan generasi pemilik dari jurnal | Aktif menuju publikasi, lalu verifikasi. Ketidakpastian menunggu rekonsiliasi. Tolak pemilik lama. Bukti harus cocok dengan niat dan versi hasil |
| Gangguan | Sebab, kepastian efek, jam UTC, penundaan server dan sampel acak host | Tanpa efek, jadwalkan 1, 2, 4, 8, 16 detik ditambah 0 sampai 999 ms, ambil maksimum dengan tenggat server. Hitung saat retry mulai. Bagi dua batas saat dibatasi, minimum satu bila semula positif. Jika waktu meluap, tahan |

Jeda aktif menunggu checkpoint. Saat publikasi, verifikasi atau rekonsiliasi, tuntaskan bukti dahulu. Lanjut hanya melepas jeda. Prioritas tidak melepasnya. Retry manual hanya untuk kegagalan aman yang sudah ditinjau, tetap mematuhi tenggat. Login, izin, kunci host, volume, ruang, jaringan, baterai dan jadwal menunggu. Integritas mengisolasi. Verifikasi ulang memerlukan hasil dengan bukti kurang dan izin biaya. Veto retensi hanya sebelum hapus. Batal melarang kerja baru dan mengalahkan retry. Host menyatukan veto semua tujuan untuk revisi sumber, memeriksa identitas bagian dan hak eksklusif sebelum membersihkan. Jangan hapus hasil atau sumber.

Host mengikat setiap perubahan ke kepala jurnal terkini dalam transaksi penulis dan menolak format asing. Hanya referensi numerik privat masuk inti. Tidak ada rahasia atau konfigurasi baru.

Host membekukan daftar anggota dan versi per tujuan. Satu konflik anggota aktif membatalkan transaksi grup. Binding menunjuk satu eksekusi, termasuk kelanjutan pada jendela baru. Selesai bersifat final. Untuk tiap potongan, debit byte sebelum I/O pada detik monoton saat permintaan dikirim, tanpa pengembalian, lepas slot setelah selesai. Simpan batas host efektif bersama peristiwa pembatasan sekali per versi hingga operator memulihkan kebijakan.

## Build plan

1. AC-1. Putar ulang satu perintah dari SQLite privat melalui probe, periksa duplikat, hak dan versi.
2. AC-2, AC-1. Perluas sampai batal saat publikasi. Buka ulang, periksa file nyata, bagian asing dan hasil ambigu.
3. AC-3, AC-4. Uji jam berulang, malam, jeda, antrean ramai dan batas arah dengan jam terkendali.
4. AC-5, AC-3. Uji tenggat, kuota, perubahan revisi dan gangguan bersama gerbang mulai. Jalankan regresi jurnal dan workspace.

## Consequences

Host menyimpan masukan untuk replay dan menjaga serialisasi. Tidak ada migrasi produk. Untuk kembali, hentikan probe, pertahankan bukti dan kembalikan paket bersama konsumennya.

## Follow-up

024 dan 031 memasang kebijakan produk. 023 memiliki keputusan hapus. Bukti inti belum mengesahkan AT15, AT17 atau TF12 secara penuh.
