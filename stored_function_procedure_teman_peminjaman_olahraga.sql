-- ============================================================
-- STORED FUNCTION DAN STORED PROCEDURE
-- Disesuaikan dengan query utama teman:
-- Database: s_stu_110_pengembalian_olahrga
-- DBMS target: MariaDB 10.4+
--
-- Struktur yang digunakan:
-- peminjam, petugas, alat, peminjaman, detail_peminjaman,
-- pengembalian, detail_pengembalian.
--
-- Catatan:
-- - Status peminjaman pada query utama: Aktif, Selesai, Dibatalkan.
-- - Function menganggap peminjam bebas jika tidak memiliki
--   transaksi berstatus 'Aktif'.
-- - Procedure mengubah status peminjaman menjadi 'Selesai'.
-- - Procedure menambahkan kembali hanya jumlah_layak ke stok_layak.
-- - Query utama yang diunggah belum berisi trigger. Karena itu,
--   penambahan stok layak dilakukan langsung oleh procedure ini.
-- - Pastikan stok sudah dikurangi saat peminjaman dibuat. Query
--   utama yang diunggah belum menunjukkan proses pengurangan stok.
-- ============================================================

USE s_stu_106fn_status_bebas_pinjamsp_proses_pengembalian_pengembalian_olahrga;

-- ------------------------------------------------------------
-- 1. STORED FUNCTION: fn_status_bebas_pinjam
-- ------------------------------------------------------------

DROP FUNCTION IF EXISTS fn_status_bebas_pinjam;

DELIMITER //

CREATE FUNCTION fn_status_bebas_pinjam(
    p_id_peminjam INT
)
RETURNS VARCHAR(20)
NOT DETERMINISTIC
READS SQL DATA
BEGIN
    DECLARE v_jumlah_aktif INT DEFAULT 0;
    DECLARE v_peminjam_ada INT DEFAULT 0;

    SELECT COUNT(*)
      INTO v_peminjam_ada
      FROM peminjam
     WHERE id_peminjam = p_id_peminjam;

    IF v_peminjam_ada = 0 THEN
        RETURN 'ID TIDAK DITEMUKAN';
    END IF;

    SELECT COUNT(*)
      INTO v_jumlah_aktif
      FROM peminjaman
     WHERE id_peminjam = p_id_peminjam
       AND status_peminjaman = 'Aktif';

    IF v_jumlah_aktif = 0 THEN
        RETURN 'BEBAS PINJAM';
    ELSE
        RETURN 'TIDAK BEBAS PINJAM';
    END IF;
END //

DELIMITER ;

-- ------------------------------------------------------------
-- 2. STORED PROCEDURE: sp_proses_pengembalian
--
-- p_detail harus berupa JSON array. Setiap elemen berisi:
-- id_detail_pinjam, jumlah_layak, jumlah_tidak_layak, keterangan.
--
-- Contoh format:
-- [
--   {
--     "id_detail_pinjam": 1,
--     "jumlah_layak": 2,
--     "jumlah_tidak_layak": 1,
--     "keterangan": "Satu alat tidak layak"
--   }
-- ]
-- ------------------------------------------------------------

DROP PROCEDURE IF EXISTS sp_proses_pengembalian;

DELIMITER //

CREATE PROCEDURE sp_proses_pengembalian(
    IN p_id_peminjaman INT,
    IN p_id_petugas INT,
    IN p_catatan_pengembalian TEXT,
    IN p_detail LONGTEXT
)
BEGIN
    DECLARE v_id_pengembalian INT;
    DECLARE v_jumlah_detail INT DEFAULT 0;
    DECLARE v_total_detail INT DEFAULT 0;
    DECLARE v_i INT DEFAULT 0;
    DECLARE v_id_detail INT;
    DECLARE v_layak INT;
    DECLARE v_tidak_layak INT;
    DECLARE v_keterangan VARCHAR(255);
    DECLARE v_status VARCHAR(20);
    DECLARE v_peminjaman_ada INT DEFAULT 0;
    DECLARE v_petugas_ada INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_detail_kembali;
        RESIGNAL;
    END;

    START TRANSACTION;

    -- Pastikan peminjaman tersedia dan masih berstatus Aktif.
    SELECT COUNT(*), MAX(status_peminjaman)
      INTO v_peminjaman_ada, v_status
      FROM peminjaman
     WHERE id_peminjaman = p_id_peminjaman;

    IF v_peminjaman_ada = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ID peminjaman tidak ditemukan';
    END IF;

    IF v_status <> 'Aktif' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Peminjaman bukan berstatus Aktif atau sudah diproses';
    END IF;

    -- Pastikan petugas tersedia.
    SELECT COUNT(*)
      INTO v_petugas_ada
      FROM petugas
     WHERE id_petugas = p_id_petugas;

    IF v_petugas_ada = 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'ID petugas tidak ditemukan';
    END IF;

    -- Validasi input JSON.
    IF p_detail IS NULL
       OR JSON_VALID(p_detail) = 0
       OR JSON_TYPE(p_detail) <> 'ARRAY' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Detail harus berupa JSON array yang valid';
    END IF;

    SET v_jumlah_detail = JSON_LENGTH(p_detail);

    SELECT COUNT(*)
      INTO v_total_detail
      FROM detail_peminjaman
     WHERE id_peminjaman = p_id_peminjaman;

    IF v_total_detail = 0 OR v_jumlah_detail <> v_total_detail THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Semua detail peminjaman harus dikembalikan sekaligus';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_detail_kembali;

    CREATE TEMPORARY TABLE tmp_detail_kembali (
        id_detail_pinjam INT NOT NULL PRIMARY KEY,
        jumlah_layak INT NOT NULL,
        jumlah_tidak_layak INT NOT NULL,
        keterangan VARCHAR(255)
    ) ENGINE=InnoDB;

    -- Ambil data setiap detail dari JSON.
    WHILE v_i < v_jumlah_detail DO

        SET v_id_detail = CAST(
            JSON_UNQUOTE(
                JSON_EXTRACT(
                    p_detail,
                    CONCAT('$[', v_i, '].id_detail_pinjam')
                )
            ) AS SIGNED
        );

        SET v_layak = CAST(
            JSON_UNQUOTE(
                JSON_EXTRACT(
                    p_detail,
                    CONCAT('$[', v_i, '].jumlah_layak')
                )
            ) AS SIGNED
        );

        SET v_tidak_layak = CAST(
            JSON_UNQUOTE(
                JSON_EXTRACT(
                    p_detail,
                    CONCAT('$[', v_i, '].jumlah_tidak_layak')
                )
            ) AS SIGNED
        );

        SET v_keterangan = JSON_UNQUOTE(
            JSON_EXTRACT(
                p_detail,
                CONCAT('$[', v_i, '].keterangan')
            )
        );

        IF v_id_detail IS NULL OR v_layak IS NULL
           OR v_tidak_layak IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'ID detail dan jumlah kondisi alat wajib diisi';
        END IF;

        INSERT INTO tmp_detail_kembali (
            id_detail_pinjam,
            jumlah_layak,
            jumlah_tidak_layak,
            keterangan
        )
        VALUES (
            v_id_detail,
            v_layak,
            v_tidak_layak,
            v_keterangan
        );

        SET v_i = v_i + 1;
    END WHILE;

    -- Pastikan detail yang dikirim milik peminjaman yang diproses.
    IF EXISTS (
        SELECT 1
          FROM tmp_detail_kembali t
          LEFT JOIN detail_peminjaman d
            ON d.id_detail_pinjam = t.id_detail_pinjam
           AND d.id_peminjaman = p_id_peminjaman
         WHERE d.id_detail_pinjam IS NULL
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ada detail yang bukan milik peminjaman ini';
    END IF;

    -- Pastikan jumlah kembali sama dengan jumlah yang dipinjam.
    IF EXISTS (
        SELECT 1
          FROM tmp_detail_kembali t
          JOIN detail_peminjaman d
            ON d.id_detail_pinjam = t.id_detail_pinjam
         WHERE t.jumlah_layak < 0
            OR t.jumlah_tidak_layak < 0
            OR t.jumlah_layak + t.jumlah_tidak_layak
               <> d.jumlah_pinjam
    ) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Total jumlah kembali harus sama dengan jumlah pinjam';
    END IF;

    -- Buat header pengembalian.
    INSERT INTO pengembalian (
        id_peminjaman,
        id_petugas,
        tanggal_kembali,
        catatan_pengembalian
    )
    VALUES (
        p_id_peminjaman,
        p_id_petugas,
        CURDATE(),
        p_catatan_pengembalian
    );

    SET v_id_pengembalian = LAST_INSERT_ID();

    -- Simpan seluruh detail pengembalian.
    INSERT INTO detail_pengembalian (
        id_pengembalian,
        id_detail_pinjam,
        jumlah_layak,
        jumlah_tidak_layak,
        keterangan
    )
    SELECT
        v_id_pengembalian,
        id_detail_pinjam,
        jumlah_layak,
        jumlah_tidak_layak,
        keterangan
    FROM tmp_detail_kembali;

    -- Kembalikan ke stok hanya alat yang kondisinya layak.
    UPDATE alat a
    JOIN detail_peminjaman dp
      ON dp.id_alat = a.id_alat
    JOIN tmp_detail_kembali t
      ON t.id_detail_pinjam = dp.id_detail_pinjam
       SET a.stok_layak = a.stok_layak + t.jumlah_layak;

    -- Sesuaikan status dengan ENUM nilai pada query utama.
    UPDATE peminjaman
       SET status_peminjaman = 'Selesai'
     WHERE id_peminjaman = p_id_peminjaman;

    DROP TEMPORARY TABLE IF EXISTS tmp_detail_kembali;

    COMMIT;
END //

DELIMITER ;

-- ------------------------------------------------------------
-- 3. CONTOH UJI FUNCTION
-- Ganti 1 dengan ID peminjam yang ada.
-- ------------------------------------------------------------

SELECT fn_status_bebas_pinjam(1) AS status_peminjam;

-- ------------------------------------------------------------
-- 4. CONTOH PEMANGGILAN PROCEDURE
-- Sesuaikan ID peminjaman, ID petugas, ID detail, dan jumlah.
-- Hapus tanda komentar hanya setelah data diperiksa.
-- ------------------------------------------------------------

-- CALL sp_proses_pengembalian(
--     1,
--     1,
--     'Pengembalian alat selesai',
--     '[
--       {
--         "id_detail_pinjam": 1,
--         "jumlah_layak": 2,
--         "jumlah_tidak_layak": 1,
--         "keterangan": "Satu alat tidak layak"
--       },
--       {
--         "id_detail_pinjam": 2,
--         "jumlah_layak": 5,
--         "jumlah_tidak_layak": 0,
--         "keterangan": "Semua alat layak"
--       }
--     ]'
-- );

-- ------------------------------------------------------------
-- 5. CEK HASIL
-- ------------------------------------------------------------

-- SELECT * FROM peminjaman;
-- SELECT * FROM pengembalian;
-- SELECT * FROM detail_pengembalian;
-- SELECT * FROM alat;
