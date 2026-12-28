# Uji penerimaan 009 · Worker file BTFS

**Hasil** — PASS untuk AC-1 hingga AC-5 pada `main` di `1d174a7`. Perubahan sejak tinjauan `b745db3` hanya menyentuh dokumen scope dan laporan tinjauan. Basis kumulatif `ace4542`, 25 berkas berubah. Pohon kerja bersih sebelum pengujian.

**Lingkungan** — macOS 27.3.1 arm64, sesi grafis, Blood 0.0.23, Python 3.9.6, Clang 21.0.0, Swift 6.4.4 dan SQLite 3.54.0. Runner memakai direktori sementara privat, profil worker 0700 dan SQLite dalam memori untuk probe tambahan.

## Perintah dari root

| Perintah | Kode keluar | Hasil |
|---|---|---|
| `git status --short --branch --untracked-files=all`, `git ls-files --others --exclude-standard` | 0 masing-masing | main unggul 7 commit, tanpa perubahan lokal atau berkas baru |
| `git merge-base ace4542 HEAD`, `git diff --check ace4542 HEAD`, `git diff --stat b745db3 HEAD` | 0 masing-masing | Basis sesuai, diff bersih, dua dokumen berubah sejak tinjauan |
| `python3 tools/check.py` | 0 | BTE 23/23, build BDSM, BTFS dan workspace lulus, lint bersih |
| `python3 tests/macos/workspace.py` | 0 | Dua klon HEAD lulus dan tetap bersih. Tiga galat sintaks yang disisipkan menghasilkan kode 1 sesuai harapan. Host saudara serta BTE mandiri lulus |
| `python3 tests/macos/file_worker.py` | 0 | Seluruh kasus worker termasuk jendela AX, perpindahan PID dan tiga penghentian migrasi lulus |
| `python3 tests/macos/verify.py` | 0 | Blood 27/27 (26 dari cache), probe, restart dengan penanda 101 dan 202 serta penolakan basis rusak lulus. Jurnal melanjutkan tujuan 1 pada 72/100. Kedua host mencetak `AX complete` dan runner mencetak `PASS` |

## Bukti penerimaan

| Kriteria | Harapan | Pengamatan |
|---|---|---|
| AC-1 | Satu penulis dan penolakan sebelum perubahan | Enam klien memperoleh PID 62463. Sembilan pesan IPC cacat atau salah versi ditolak, mode latar tetap mati. Probe UID membedakan pemilik, pengguna lain dan kegagalan pencarian. Dua jendela bertahan selama pemulihan lambat. |
| AC-2 | Tutup sesuai preferensi, login atas izin dan jeda bertahan | Menutup satu jendela menyisakan jendela lain. Mode latar mempertahankan worker saat jendela terakhir ditutup. Saat mode latar mati, pengguna bisa membatalkan atau keluar penuh. Setelah keluar dan membuka lagi, AX membaca transfer 7 dijeda, 18 byte, versi 2. Worker pengganti menolak perintah keluar dari sesi lama sebelum pengiriman. LaunchAgent terisolasi aktif setelah izin dan gagal memulai worker setelah izin dicabut. |
| AC-3 | Sesi dan jurnal konsisten saat proses mati | Skema v2 memuat 21 tabel. Tab, cache, snapshot dan izin awal bertahan. Setelah 400 transisi, 400 peristiwa tersimpan dan WAL berukuran 1.048.576 byte. SIGKILL sebelum commit membatalkan perubahan tanpa peristiwa tersisa. Setelah balasan, status dan jurnal sama-sama memuat jeda versi 2 pada 18 byte. Integritas dan foreign key lulus. Saat membuka database, `apps/btfs/store.c` memeriksa nilai foreign_keys=1, synchronous=2 (FULL) dan wal_autocheckpoint=256. |
| AC-4 | Cadangan valid mendahului migrasi dan mutasi tertahan saat bukti meragukan | Penghentian pada marker, migrasi dan commit menyisakan cadangan v1 utuh. Profil asing, staging berubah, registri hilang, hak salah, tujuan berubah versi, izin basi dan publikasi tanpa bukti sah menahan perubahan. Konflik DDL kembali ke v1 dan skema 99 tetap utuh. Setelah pemulihan bukti, v2 siap dengan riwayat semula. |
| AC-5 | Akses per akun, diagnostik privat dan bukti tetap tersedia | Putus akun pertama mempertahankan akses akun kedua. Sesi sementara hilang saat restart. Login ulang hanya mengaktifkan pekerjaan berizin pada akun yang sama. Telemetri awal 0. Pratinjau menyamarkan lokasi, pencarian rahasia uji pada keluaran serta berkas SQLite menghasilkan nol kecocokan. Hapus riwayat menyisakan hasil akhir, bagian sementara, hak dan bukti segmen. |

## Pemeriksaan tambahan dari tinjauan

Probe berikut keluar 0. SQLite menolak perubahan kemampuan tanpa kenaikan versi pada koneksi dan tujuan serta pemindahan akun ke koneksi kedua. Kedua perubahan kemampuan dengan versi 2 diterima. Akun tetap terikat ke koneksi 1. Pemeriksaan integritas dan foreign key lulus.

```sh
python3 - <<'PY'
import ast, pathlib, sqlite3
db = sqlite3.connect(':memory:')
db.execute('PRAGMA foreign_keys=ON')
db.execute('PRAGMA temp_store=MEMORY')
schema = ''.join(ast.literal_eval(row.strip().rstrip(';')) for row in pathlib.Path('apps/btfs/schema.h').read_text().splitlines() if row.strip().startswith('"'))
db.executescript(schema)
print(sqlite3.sqlite_version, db.execute('PRAGMA user_version').fetchone())
db.execute("INSERT INTO connections(id,endpoint,alias,mode,environment,observed_at) VALUES(1,'a','a','rw','test',1),(2,'b','b','rw','test',1)")
db.execute("INSERT INTO accounts(id,connection,alias) VALUES(1,1,'a')")
db.execute("INSERT INTO destinations(id,endpoint,alias,mode) VALUES(1,'a','a','rw')")
for table, assignment, reason in [('connections','capabilities=1','new connection version required'), ('destinations','capabilities=1','new destination version required'), ('accounts','connection=2','immutable account connection')]:
    try:
        db.execute(f'UPDATE {table} SET {assignment} WHERE id=1')
    except sqlite3.IntegrityError as error:
        assert str(error) == reason
        print(table,error)
    else:
        raise AssertionError(table)
for table in ('connections','destinations'):
    assert db.execute(f'SELECT capabilities,version FROM {table} WHERE id=1').fetchone() == (0,1)
    db.execute(f'UPDATE {table} SET capabilities=1,version=2 WHERE id=1')
    assert db.execute(f'SELECT capabilities,version FROM {table} WHERE id=1').fetchone() == (1,2)
    print(table,'version 2 accepted')
assert db.execute('SELECT connection FROM accounts').fetchall() == [(1,)]
assert db.execute('PRAGMA foreign_key_check').fetchall() == []
assert db.execute('PRAGMA integrity_check').fetchall() == [('ok',)]
db.close()
PY
```

## Batas bukti

Seluruh kasus penerimaan yang diminta dijalankan. Tidak ada kegagalan tak terduga. Pemeriksaan UID lintas pengguna dan panggilan Keychain memakai pengganti uji. Runner memeriksa plist privat dan menjalankan jalur login langsung. Login ulang macOS sungguhan, Keychain pengguna, pemasangan paket dan layanan eksternal berada di luar pengujian ini. Tiga variasi tambahan dari tinjauan dijalankan terpisah dari runner permanen.
