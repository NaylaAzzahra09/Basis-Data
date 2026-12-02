-- 03_trigger_stock.sql
-- Database: s_stu_110_pengembalian_olahrga
-- Jalankan setelah seluruh tabel dibuat.
-- Pastikan tabel alat dan detail_peminjaman menggunakan ENGINE=InnoDB.

-- USE s_stu_110_pengembalian_olahrga;

DROP TRIGGER IF EXISTS trg_validasi_stok;
DROP TRIGGER IF EXISTS trg_kurangi_stok;

DELIMITER //

-- 1. Validasi stok sebelum detail peminjaman ditambahkan.
CREATE TRIGGER trg_validasi_stok
BEFORE INSERT ON detail_peminjaman
FOR EACH ROW
BEGIN
    DECLARE v_stok INT DEFAULT NULL;

    -- Mengunci baris alat sampai transaksi selesai agar stok tidak
    -- berubah bersamaan oleh transaksi lain.
    SELECT stok_layak
      INTO v_stok
      FROM alat
     WHERE id_alat = NEW.id_alat
     FOR UPDATE;

    IF v_stok IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Alat tidak ditemukan';
    ELSEIF NEW.jumlah_pinjam <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Jumlah pinjam harus lebih dari 0';
    ELSEIF v_stok < NEW.jumlah_pinjam THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Stok alat tidak mencukupi';
    END IF;
END//

-- 2. Kurangi stok setelah detail peminjaman berhasil ditambahkan.
CREATE TRIGGER trg_kurangi_stok
AFTER INSERT ON detail_peminjaman
FOR EACH ROW
BEGIN
    UPDATE alat
       SET stok_layak = stok_layak - NEW.jumlah_pinjam
     WHERE id_alat = NEW.id_alat;
END//

DELIMITER ;

-- Verifikasi trigger:
SHOW TRIGGERS
WHERE `Trigger` IN ('trg_validasi_stok', 'trg_kurangi_stok');
