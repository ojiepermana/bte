# Alasan uji kelayakan

## Context

Scope 001 menguji rekomendasi bagian 8 PRD BTE pada satu Mac. Bukti kompilasi saja tidak menjawab apakah jendela muncul atau data bertahan.

## Options considered

1. Satu program dengan pilihan mode lebih singkat tetapi bisa menyembunyikan dependensi desktop.
2. Tiga target lokal memakai satu toolchain. Perlu menjalankan beberapa proses tetapi bukti isolasi dan restart bisa diulang.
3. Dua paket rilis dan layanan jaringan menguji distribusi lebih awal tetapi mencampur kegagalan izin dan jaringan dengan kelayakan dasar.

## Rationale

SQLite sistem mengurangi kebutuhan paket tambahan. Pembacaan bertahap sinkron memungkinkan pembatalan yang dapat diulang dan membatasi masa pinjam memori. Hasilnya tidak menjamin pembatalan saat I/O memblokir atau callback dari utas lain.
