# Host unduhan BDSM

## Stack

Blood UI, desktop dan BTE. Worker Blood memakai SQLite sistem, soket Unix dan Keychain melalui adapter macOS. Lihat [manifest](package.blood).

## Commands

Dari root, gunakan `python3 tools/check.py bdsm`. Untuk menguji siklus worker dan jendela pada sesi grafis, jalankan `python3 tests/macos/worker.py`. Runner menyediakan profil sementara privat dan mengisolasi login serta Keychain.

_Drafted by /audit from the repo, worth a quick human pass. Edit freely: once a line stops matching this draft, later runs treat it as curated and will flag rather than overwrite it._
