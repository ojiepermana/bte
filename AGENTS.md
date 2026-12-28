# Blood Transfer

## Stack

Blood 0.0.23 pada macOS Apple Silicon. Host grafis memakai Blood UI dan SQLite sistem melalui C. Pengujian memakai Python 3.9+, Clang dan Swift dari Command Line Tools.

## Build approach

Tracer Bullet. Buktikan satu masukan nyata sampai hasil yang dapat diperiksa sebelum memperluas alur.

## Commands

Dari root, jalankan `python3 tools/check.py` untuk semua target. Tambahkan `bte` untuk inti luring, `bdsm` atau `btfs` untuk satu host.
Uji skrip dari dua salinan HEAD dengan `python3 tests/macos/workspace.py`.
Untuk menguji jendela dan restart pada sesi grafis, lihat [panduan Mac](tests/macos/README.md).

## Specs

Lihat [progres](docs/scope/index.md), [spesifikasi root](docs/specs/_root/) dan [batas paket](docs/bte.md#2-satu-workspace-dua-produk-mandiri).

## Rules

* Pertahankan versi di `workspace.blood` dan simpan `package.lock` bersama perubahan dependensi.
* Gunakan namespace paket, indentasi empat spasi dan `*_tests.blood` di samping kode yang diuji.
* Jaga inti BTE bebas UI, skema produk dan SDK konkret. Host tidak memanggil aplikasi saudara.
* Deklarasikan simbol FFI dan callback yang diperlukan di manifest pemilik. Jangan gunakan TLS atau kriptografi bawaan Blood di jalur produksi.
* Jalankan contoh yang menulis SQLite hanya di direktori sementara privat.

## Context files

- [apps/bdsm/AGENTS.md](apps/bdsm/AGENTS.md) (Host unduhan BDSM)
- [apps/btfs/AGENTS.md](apps/btfs/AGENTS.md) (Host file BTFS)
- [apps/probe/AGENTS.md](apps/probe/AGENTS.md) (Konsumen contoh BTE tanpa UI)
- [packages/bte/AGENTS.md](packages/bte/AGENTS.md) (Inti tanpa UI)
- [shared/macos/AGENTS.md](shared/macos/AGENTS.md) (Adapter referensi reservasi lokal)
- [shared/desktop/AGENTS.md](shared/desktop/AGENTS.md) (Komponen visual bersama)

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
