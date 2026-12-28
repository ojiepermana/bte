# 005 · Fondasi desktop

Kedua fitur memenuhi AC-1 sampai AC-4 [spesifikasi 0003](../../specs/_root/0003-fondasi-desktop.md). Pada jendela awal hanya 12 dari 100.000 baris terlihat. Teks besar menyisakan sembilan baris dan ukuran minimum menyisakan empat. Progres, laju dan ETA memiliki tenggat terpisah. Jeda mengubah status saat aksi diterima.

[Implementasi dan verifikasi](development-report.md) · [Review independen](review-report.md) · [Pengujian penerimaan](test-report.md) · [Cara mengulang](../../../tests/macos/README.md#daftar-contoh-dan-aksesibilitas)

## Penanggung jawab dan bukti

Leader gpt-6.3-astra medium menulis spesifikasi, kode, tes dan dokumentasi di sesi utama. Semua peran pendamping memakai subagent Codex. Model dan tingkat penalaran diperiksa dari turn_context. Architect gpt-6.3-astra xhigh memeriksa draf. Peran berikut memakai gpt-6.2-sol.

Developer high memvalidasi e2310fb. Reviewer high meminta perbaikan pada bda67b4. Developer medium mengonfirmasi risiko pemotongan. Debugger high mereproduksi [BUG-001](bugs/BUG-001.md) dalam satu percobaan. Developer medium baru menguji b5a72e6. Reviewer high baru menyetujui 26355f6 setelah menguji kedua host. Tester medium menjalankan empat perintah pada b59b1cb. Setelah laporan terhenti, Tester medium baru mengulang tes desktop dan AppKit pada SHA yang sama. Leader menyusun bukti dari kedua eksekusi.

Gate pengembangan, review dan tes lulus pada revisi workflow `ff6eabc3ff115fed5cd743b465bf86c784289c7be389f8784dbc5adf87c8cd22`. Sesudah itu hanya bukti, indeks, changelog dan status dokumen berubah. Saat sinkronisasi, workflow mengadopsi centang yang didukung bukti tersebut.

## Batas dan pemulihan

Data simulasi dalam memori dan aksi aksesibilitas AppKit menguji fondasi kedua host. Audio VoiceOver belum diperiksa. B01 penuh tetap memerlukan worker produk. BTE, format data dan dependensi tidak berubah. Untuk rollback kembalikan komponen desktop dan pengujian terkait bersama tanpa migrasi.

## Riwayat main

Repositori bte dari 325a753, publikasi langsung ke main tanpa PR atau merge. SHA penutupan dapat diperiksa dengan `git log -1 --format=%H -- docs/scope/005-root-fondasi-desktop/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| `5ed3f7d41b8bda73ec1920dc3a06fce1172203c9` | architect · design | docs(desktop): tetapkan kontrak daftar virtual dan aksesibilitas | `docs/scope/005-root-fondasi-desktop.md`, `docs/specs/_root/0003-fondasi-desktop.md` |
| `dc727bc0f80ffe45f9a1e877e42dcf83105311c1` | develop · desktop | feat(desktop): tampilkan daftar virtual dengan aksi berlabel dan batas pembaruan | `shared/desktop/list.blood`, `shared/desktop/window.blood` |
| `e2310fb8d53edb226e216c3a33626c3b48cc8259` | develop · desktop | test(desktop): periksa fokus dan aksi aksesibilitas pada kedua host | `shared/desktop/list_tests.blood`, `tests/macos/README.md`, `tests/macos/desktop.m`, `tests/macos/desktop.py`, `tests/macos/verify.py` |
| `bda67b430b84552316309458959be8e34927663b` | develop · desktop | docs(desktop): catat bukti fokus dan render pada kedua host | `docs/scope/005-root-fondasi-desktop.md`, `docs/scope/005-root-fondasi-desktop/development-report.md` |
| `9676a520223ef0d48a90edc13b9393705569c381` | review · desktop | docs(review): catat risiko pemotongan teks dan cakupan pintasan | `docs/scope/005-root-fondasi-desktop/review-report.md` |
| `b5a72e6061dddbc08cc19afa3c1d7f7d8b75f911` | develop · desktop | fix(desktop): jaga label teks besar saat ukuran jendela berubah | `docs/scope/005-root-fondasi-desktop/bugs/BUG-001.md`, `shared/desktop/window.blood`, `tests/macos/desktop.m` |
| `26355f6da8c41db7d74af3601b0143768de51b67` | develop · desktop | docs(desktop): buktikan label dan navigasi pada ukuran minimum | `docs/scope/005-root-fondasi-desktop/development-report.md` |
| `b59b1cb30a8c7e0cce325e1aaa09ad7c9ee729ea` | review · desktop | docs(review): setujui perbaikan ukuran dan pintasan desktop | `docs/scope/005-root-fondasi-desktop.md`, `docs/scope/005-root-fondasi-desktop/review-report.md` |
| `8cd73b284c712a7d4b664a234cf45d943755e956` | test · desktop | docs(test): catat penerimaan dan regresi kedua host macOS | `docs/scope/005-root-fondasi-desktop.md`, `docs/scope/005-root-fondasi-desktop/test-report.md` |
