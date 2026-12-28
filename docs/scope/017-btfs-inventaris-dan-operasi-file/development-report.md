# 017 · Bukti pengembangan

Astra 6.3 medium menulis kode dan uji langsung di sesi utama. Scout Astra xhigh memetakan panel, izin dan reservasi. Validator Astra high menemukan BUG-004. Empat investigasi Sol high hanya membaca dan menguji. Perbaikan oleh Astra. Lihat [ARC](bugs/BUG-001.md), [nama](bugs/BUG-002.md), [tabel](bugs/BUG-003.md) dan [izin leluhur](bugs/BUG-004.md).

Pada d15151d dan uji 1a04d06 di macOS arm64, seluruh perintah di bawah keluar 0. Profil dan file sintetis berada di direktori privat sementara.

| Perintah | Yang diamati |
|---|---|
| `python3 tests/macos/inventory.py` | AC-1 dan AC-3. Ukuran serta SHA256 satu file cocok dengan Python. Dua nama berbeda terlipat sama. Folder tertutup dan symlink muncul sebagai pengecualian. |
| Uji yang sama, dua peluncuran AppKit | AC-2. Tabel terlihat. Filter menghasilkan satu baris. Induk dan anak menghasilkan dua file dengan tujuh byte. Batal mempertahankan pilihan, menahan mutasi dan membuka kartu Salin satu file. |
| Uji yang sama, worker | AC-3 dan AC-4. Folder baru terlihat di disk. Rename dan hapus dengan persetujuan berhasil. Izin lama, revisi berubah, akar, jalur keluar, pemakaian ulang dan reservasi sesudah SIGKILL ditolak. Perubahan mode akar ke 0770 menahan rename dari dua titik awal. |
| `python3 tools/check.py btfs` | Pemeriksaan, lint tanpa temuan dan build berhasil. |
| `python3 tests/macos/connections.py` dan `python3 tests/macos/panels.py` | Izin pada panel dan antrean, pemulihan tab, migrasi, salinan 3.072.256 byte serta restart tetap benar. |

Satu sesi worker menampung sampai 9.999 entri di luar akar. Batas menghasilkan status parsial. Checksum interaktif dibatasi 64 MiB untuk menjaga waktu respons worker. Pengguna perlu menjaga pohon lokal stabil selama efek seperti kontrak 006. Transaksi reservasi melindungi penulis yang memakai registri bersama. Tidak ada penghapusan berulang otomatis.

Validator kedua Astra high mengulang inventory.py pada 1a04d06 dan memeriksa 18 variasi perubahan mode pada tiga tingkat sebelum tinjauan atau persetujuan. Semuanya menahan perubahan. Sesudah hak pulih, rename baru berhasil.

## Putaran perbaikan review

Pada 54050c9, pemeriksaan revisi dibatasi per halaman. Pada 9070a4e setiap folder rekursif dikirim sekali bersama hasil buka. Lihat [BUG-005](bugs/BUG-005.md) dan [BUG-006](bugs/BUG-006.md). Dua investigasi Sol high hanya membaca. Astra menerapkan perubahan. Uji ulang `python3 tests/macos/inventory.py` dan `python3 tools/check.py btfs` keluar 0. Pohon sedalam 300 folder dengan 9.301 entri selesai. Permintaan terlama 0,060 detik. Folder tak terbaca tetap membawa jenis dan alasan pada satu baris. Verifikasi yang dibatalkan, terputus atau menemukan perubahan menahan operasi.

## Perubahan antarhalaman

Pada 761edcb Astra memeriksa kembali kelompok file dari awal sebelum menyatakan hasil lengkap. Pemeriksaan akhir memakai deskriptor akar dan membatasi waktu sejak permintaan masuk ke 1,5 detik. Apabila habis, hasil parsial. Ini bukan snapshot atomik terhadap penulis di luar koordinasi. Lihat [BUG-007](bugs/BUG-007.md) dari review kedua dan investigasi Sol high. `python3 tests/macos/inventory.py` dan `python3 tools/check.py btfs` keluar 0. Perubahan file pertama dan terakhir saat verifikasi sama sama menahan pembuatan folder. Permintaan terlama pada pohon dalam 0,060 detik.

Validator Astra high menemukan halaman transisi juga bisa membawa baris. Uji tambahan terhadap baris pertama dan terakhir sesungguhnya lulus dengan alasan Isi berubah. Uji permanen kini membaca baris terakhir pada halaman transisi juga.
