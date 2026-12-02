-- Bukti 1: Tampilkan struktur fisik lengkap tabel transaksi
SHOW CREATE TABLE peminjaman;
SHOW CREATE TABLE detail_pengembalian;

-- Bukti 2: Tampilkan daftar 9 relasi Foreign Key yang aktif
SELECT 
    TABLE_NAME, 
    COLUMN_NAME, 
    CONSTRAINT_NAME, 
    REFERENCED_TABLE_NAME, 
    REFERENCED_COLUMN_NAME
FROM INFORMATION_SCHEMA.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = DATABASE()
  AND REFERENCED_TABLE_NAME IS NOT NULL;



-- Uji gagal CHECK: Tanggal jatuh tempo lebih awal dari tanggal pinjam
INSERT INTO peminjaman (id_peminjam, id_petugas, tanggal_pinjam, tanggal_jatuh_tempo, tujuan_peminjaman)
VALUES (1, 1, '2026-11-30', '2026-11-29', 'Uji Tolak Check');