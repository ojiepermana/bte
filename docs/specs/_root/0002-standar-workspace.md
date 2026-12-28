# 0002. Standar pemeriksaan workspace

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Satu perintah memeriksa inti dan kedua desktop. Pengembang bisa memilih satu target dan melihat tahap yang gagal tanpa membuka jendela.

## Context

[Scope 002](../../scope/002-root-standar-workspace.md) mengikuti [batas paket BTE](../../bte.md#2-satu-workspace-dua-produk-mandiri). Uji grafis 001 memerlukan sesi aktif. Pemeriksaan Blood di root bisa memuat paket UI walaupun pengembang hanya mengubah inti.

## Requirements

* AC-1. Dua salinan Git bersih menghasilkan kelulusan yang sama untuk seluruh workspace tanpa mengubah masukan.
* AC-2. Kesalahan pada satu target memberi nama target, tahap dan status keluar gagal. Target sehat bisa dijalankan sendiri.
* AC-3. BTE menjalankan pemeriksaan tipe, lint dan tes secara luring tanpa cache paket, UI atau desktop.

## Options considered

Perintah manual di root mudah tertukar dan memakai cache lokal. Skrip Python dapat mengisolasi masukan dan menampilkan kegagalan dengan cara yang sama pada setiap Mac.

## Decision

Gunakan Python 3.9+ dan Blood 0.0.23 yang sudah dipakai di 001. Pertahankan uji grafis terpisah. Tidak ada layanan CI atau dependensi baru.

## Standard definition

Jalankan `python3 tools/check.py` sebelum mengintegrasikan perubahan. Untuk diagnosis tambahkan `bte`, `bdsm` atau `btfs`. Jalankan BTE sebagai paket mandiri dengan cache kosong. Periksa dan lint host beserta desktop bersama, lalu bangun entry masing masing. Periksa pula workspace asli termasuk probe pada jalur lengkap. Gunakan direktori sementara, bandingkan lock dan hentikan target bila langkahnya gagal. Terapkan langsung untuk semua perubahan. Ikuti [konvensi kode](../../../AGENTS.md).

## Rationale

Paket mandiri membuat dependensi UI yang tak disengaja terlihat. Pemeriksaan gabungan menangkap kesalahan manifest yang bisa luput pada pemeriksaan terpisah. Store lokal Blood harus diinisialisasi sebelum memakai `--frozen`.

## Consequences

Salinan baru membutuhkan waktu kompilasi dan akses awal ke paket terkunci untuk desktop. Uji penerimaan mengulang perintah lengkap dari dua checkout, menyisipkan kesalahan sementara pada tiap target dan menguji inti tanpa host. Tidak ada migrasi. Jika perlu, kembalikan perubahan alat dan jalankan perintah Blood secara manual.

## Bukti desain

Inspeksi independen arch002 pada 8611922 mengidentifikasi risiko pemuatan UI di root. Percobaan lokal membuktikan dua tes dijalankan dari paket mandiri dengan cache kosong dan mode luring. Build BDSM bersama desktop di direktori sementara mempertahankan isi lock. Audit 632916d mencatat kelima anggota di bawah pedoman root.
