-- 04_testing_trigger.sql
-- Jalankan SETELAH 03_trigger_stock.sql berhasil.
-- Script ini memakai data yang SUDAH ADA pada tabel peminjam, petugas,
-- peminjaman, dan alat. Tidak membuat data master dummy.

-- USE s_stu_110_pengembalian_olahrga;

-- Ambil satu transaksi peminjaman dan satu alat yang sudah ada.
-- Jika salah satu hasilnya NULL, isi variabel secara manual dari data Anda.
SET @id_peminjaman_test = (SELECT MIN(id_peminjaman) FROM peminjaman);
SET @id_alat_test       = (SELECT MIN(id_alat) FROM alat);

SELECT @id_peminjaman_test AS id_peminjaman_test,
       @id_alat_test AS id_alat_test;

-- Periksa stok awal. Catat nilainya untuk bukti screenshot.
SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;

-- =========================================================
-- A. UJI COMMIT
-- Jika berhasil, stok berkurang 1 dan data detail tersimpan.
-- Perintah COMMIT bersifat permanen.
-- =========================================================
START TRANSACTION;

INSERT INTO detail_peminjaman
    (id_peminjaman, id_alat, jumlah_pinjam)
VALUES
    (@id_peminjaman_test, @id_alat_test, 1);

SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;

COMMIT;

-- Cek hasil setelah COMMIT.
SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;

SELECT *
  FROM detail_peminjaman
 WHERE id_peminjaman = @id_peminjaman_test
 ORDER BY id_detail_pinjam DESC;

-- =========================================================
-- B. UJI ROLLBACK
-- Jika berhasil, perubahan stok dan INSERT dibatalkan.
-- Stok tetap sama seperti setelah pengujian COMMIT.
-- =========================================================
START TRANSACTION;

INSERT INTO detail_peminjaman
    (id_peminjaman, id_alat, jumlah_pinjam)
VALUES
    (@id_peminjaman_test, @id_alat_test, 1);

-- Sebelum ROLLBACK, stok sementara berkurang 1.
SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;

ROLLBACK;

-- Setelah ROLLBACK, stok kembali ke nilai sebelum bagian B.
SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;

-- =========================================================
-- C. UJI STOK TIDAK MENCUKUPI (JALANKAN TERPISAH)
-- Lepas komentar pada query di bawah, lalu jalankan satu kali.
-- Jumlah yang diminta dibuat lebih besar dari stok saat ini.
-- Hasil yang diharapkan: error "Stok alat tidak mencukupi".
-- =========================================================
-- SET @stok_saat_ini = (
--     SELECT stok_layak FROM alat WHERE id_alat = @id_alat_test
-- );
-- INSERT INTO detail_peminjaman
--     (id_peminjaman, id_alat, jumlah_pinjam)
-- VALUES
--     (@id_peminjaman_test, @id_alat_test, @stok_saat_ini + 1);

-- Periksa stok terakhir.
SELECT id_alat, nama_alat, stok_layak
  FROM alat
 WHERE id_alat = @id_alat_test;
