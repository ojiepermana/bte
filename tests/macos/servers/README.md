# B03 untuk server file

Jalankan dari root pada macOS Apple Silicon dengan Clang. Gunakan prefix privat
untuk libcurl, libssh2 dan Python. Contoh dengan micromamba yang sudah tersedia
di PATH memakai versi yang diuji. Perlu sekitar 18 GiB ruang sementara untuk
`--large`. Tidak ada instalasi global.

```sh
(
    set -eu
    umask 077
    temp=$(mktemp -d)
    trap 'rm -rf "$temp"' EXIT
    export MAMBA_ROOT_PREFIX="$temp/mamba"
    prefix="$temp/dep"
    micromamba create --no-rc -y --prefix "$prefix" --channel conda-forge \
        libcurl=8.24.0 libssh2=1.11.1 python=3.12 pip
    "$prefix/bin/python" -m pip --isolated install --no-cache-dir \
        pyftpdlib==2.2.0 pyopenssl==26.5.1 asyncssh==2.25.0
    "$prefix/bin/python" tests/macos/servers/loopback.py
    "$prefix/bin/python" tests/macos/servers/loopback.py --large
)
```

Tambah `--protocol ftp`, `--protocol ftps` atau `--protocol sftp` untuk membatasi
satu layanan. Pengujian membuat akun, kata sandi, sertifikat, kunci host dan
isi sintetis dalam lingkungan sementara. Layanan mendengarkan hanya di
127.0.0.1 pada port dinamis. Bukti berlaku untuk loopback dan build ini.

Uji biasa memeriksa izin, daftar, isi biner, penolakan identitas, lanjut
baca dan tulis, perubahan ekor, penghentian serta penyambungan kembali.
Uji besar mengirim dan mengunduh 4.295.103.875 byte per protokol. Setiap
arah memakai pekerjaan kedua yang dibatalkan saat pekerjaan pertama aktif.
Setiap transfer membutuhkan pembacaan penuh pembanding. Probe gagal bila
masih ada handle terpasang atau callback host berjalan setelah batch selesai.

## Kontrak worker

`shared/macos/servers/Server.h` dipakai dari worker native dengan libcurl
minimal 8.14.1, backend libssh2 dan dukungan file besar. Worker memeriksa
hasil `bte_server_init` saat startup dan mengikat identitas build ke bukti
sesi. Panggil `curl_global_cleanup` setelah seluruh worker berhenti.

Host memegang akar server terkendali yang menjamin tidak ada tautan atau
perubahan bersamaan. FTP dan SFTP melalui libcurl tidak menyediakan
pembukaan eksklusif portabel. Tanpa jaminan itu, kosongkan `controlled`.
Untuk unggahan baru, reservasi nama unik yang belum dipakai. Untuk lanjut,
pegang bagian eksklusif sesuai pemilik dan generasi jurnal. Host menolak
tautan ketika membuka deskriptor lokal. Simpan snapshot sumber tetap beku.

Izin `permit` memeriksa kendali 0005, sesi, profil, hak, stabilitas dan kuota
pada tiap blok. Hasil uji lanjut hanya berlaku untuk arah yang diuji. Mode
`probe` memerlukan izin uji tersendiri dan hanya boleh memakai bagian uji.
Catat hasil dan waktu UTC di jurnal privat. Hasil gagal dengan `reconcile`
memerlukan pemeriksaan efek sebelum tindakan berikutnya. Posisi unggahan
mengukur byte yang diserahkan ke libcurl. Periksa panjang bagian yang
diterima server saat memulihkan pekerjaan. Adapter tidak menerbitkan,
menghapus atau mengulang otomatis.
