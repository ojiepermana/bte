# Reservasi lokal macOS

[Format 1](../../docs/specs/bte/0003-reservasi-lokal.md) memakai Swift dan SQLite sistem. Dari root, jalankan `python3 tests/macos/reservations.py` untuk mencoba dua proses dalam direktori sementara privat.

LocalPath memeriksa komponen menurut byte UTF8. Reservations memegang transaksi penulis saat mengambil atau melepas hak. Publication memakai nama beku dan memerlukan bukti kontrol host sebelum publikasi. Jaga jurnal pekerjaan tetap privat di host.

_Drafted by /sync from the introducing change, worth a quick human pass._
