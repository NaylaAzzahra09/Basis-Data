-- ============================================================
-- FILE VIEW DATABASE PEMINJAMAN ALAT OLAHRAGA
-- Database: s_stu_110_pengembalian_olahrga
-- Jalankan setelah seluruh tabel dibuat.
-- ============================================================

USE s_stu_106_pengembalian_olahrga;

-- 1. Daftar peminjaman beserta peminjam dan petugas
CREATE OR REPLACE VIEW view_daftar_peminjaman AS
SELECT
    p.id_peminjaman,
    pm.nim,
    pm.nama_peminjam,
    pt.nama_petugas,
    p.tanggal_pinjam,
    p.tanggal_jatuh_tempo,
    p.tujuan_peminjaman,
    p.nomor_surat_persetujuan,
    p.status_peminjaman
FROM peminjaman p
JOIN peminjam pm ON p.id_peminjam = pm.id_peminjam
JOIN petugas pt ON p.id_petugas = pt.id_petugas;

-- 2. Detail alat dan jumlah yang dipinjam
CREATE OR REPLACE VIEW view_detail_peminjaman AS
SELECT
    dp.id_detail_pinjam,
    p.id_peminjaman,
    pm.nim,
    pm.nama_peminjam,
    a.id_alat,
    a.nama_alat,
    k.nama_kategori,
    dp.jumlah_pinjam,
    p.tanggal_pinjam,
    p.tanggal_jatuh_tempo,
    p.status_peminjaman
FROM detail_peminjaman dp
JOIN peminjaman p ON dp.id_peminjaman = p.id_peminjaman
JOIN peminjam pm ON p.id_peminjam = pm.id_peminjam
JOIN alat a ON dp.id_alat = a.id_alat
JOIN kategori_alat k ON a.id_kategori = k.id_kategori;

-- 3. Status pengembalian, termasuk transaksi yang belum kembali
CREATE OR REPLACE VIEW view_status_pengembalian AS
SELECT
    p.id_peminjaman,
    pm.nim,
    pm.nama_peminjam,
    p.tanggal_pinjam,
    p.tanggal_jatuh_tempo,
    p.status_peminjaman,
    pg.id_pengembalian,
    pg.tanggal_kembali,
    pt.nama_petugas AS petugas_penerima,
    pg.catatan_pengembalian,
    CASE
        WHEN pg.id_pengembalian IS NULL THEN 'Belum Dikembalikan'
        ELSE 'Sudah Dikembalikan'
    END AS status_pengembalian
FROM peminjaman p
JOIN peminjam pm ON p.id_peminjam = pm.id_peminjam
LEFT JOIN pengembalian pg ON p.id_peminjaman = pg.id_peminjaman
LEFT JOIN petugas pt ON pg.id_petugas = pt.id_petugas;

-- 4. Detail kondisi alat saat dikembalikan
CREATE OR REPLACE VIEW view_detail_pengembalian AS
SELECT
    pg.id_pengembalian,
    pg.id_peminjaman,
    pg.tanggal_kembali,
    pm.nim,
    pm.nama_peminjam,
    a.id_alat,
    a.nama_alat,
    dp.jumlah_pinjam,
    dpg.jumlah_layak,
    dpg.jumlah_tidak_layak,
    dpg.keterangan
FROM pengembalian pg
JOIN peminjaman p ON pg.id_peminjaman = p.id_peminjaman
JOIN peminjam pm ON p.id_peminjam = pm.id_peminjam
JOIN detail_pengembalian dpg ON pg.id_pengembalian = dpg.id_pengembalian
JOIN detail_peminjaman dp ON dpg.id_detail_pinjam = dp.id_detail_pinjam
JOIN alat a ON dp.id_alat = a.id_alat;

-- 5. Stok alat berdasarkan kategori
CREATE OR REPLACE VIEW view_stok_alat AS
SELECT
    a.id_alat,
    a.nama_alat,
    k.nama_kategori,
    a.stok_layak,
    a.keterangan
FROM alat a
JOIN kategori_alat k ON a.id_kategori = k.id_kategori;

-- 6. Rekap jumlah alat layak dan tidak layak per transaksi pengembalian
CREATE OR REPLACE VIEW view_rekap_pengembalian AS
SELECT
    pg.id_pengembalian,
    pg.id_peminjaman,
    pg.tanggal_kembali,
    pm.nim,
    pm.nama_peminjam,
    COUNT(dpg.id_detail_kembali) AS jumlah_jenis_alat,
    SUM(dpg.jumlah_layak) AS total_jumlah_layak,
    SUM(dpg.jumlah_tidak_layak) AS total_jumlah_tidak_layak
FROM pengembalian pg
JOIN peminjaman p ON pg.id_peminjaman = p.id_peminjaman
JOIN peminjam pm ON p.id_peminjam = pm.id_peminjam
JOIN detail_pengembalian dpg ON pg.id_pengembalian = dpg.id_pengembalian
GROUP BY
    pg.id_pengembalian,
    pg.id_peminjaman,
    pg.tanggal_kembali,
    pm.nim,
    pm.nama_peminjam;

-- Pengujian: jalankan SELECT satu per satu
SELECT * FROM view_daftar_peminjaman;
SELECT * FROM view_detail_peminjaman;
SELECT * FROM view_status_pengembalian;
SELECT * FROM view_detail_pengembalian;
SELECT * FROM view_stok_alat;
SELECT * FROM view_rekap_pengembalian;

