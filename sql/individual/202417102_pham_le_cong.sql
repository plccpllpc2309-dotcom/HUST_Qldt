-- Cau 1 | CB (SELECT) | Liet ke hoa don hoc phi con no ky 20251
SELECT t.tuition_id, t.student_id, u.full_name, t.total_credits,
       t.total_amount, t.paid_amount, (t.total_amount - t.paid_amount) AS con_no, t.status
FROM   tuitions t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.semester_id = '20251'
  AND  t.status IN ('UNPAID', 'PARTIAL')
ORDER  BY con_no DESC, t.student_id;

-- Cau 2 | CB (SELECT) | Thong ke hoc phi phai thu, da thu, con no theo ky
SELECT t.semester_id,
       COUNT(*) AS so_hoa_don,
       SUM(t.total_amount) AS tong_phai_thu,
       SUM(t.paid_amount)  AS tong_da_thu,
       SUM(t.total_amount - t.paid_amount) AS tong_con_no
FROM   tuitions t
GROUP  BY t.semester_id
ORDER  BY t.semester_id DESC;

-- Cau 3 | CB (SELECT) | Thong ke thanh toan theo phuong thuc
SELECT p.payment_method, COUNT(*) AS so_giao_dich, SUM(p.amount) AS tong_tien, ROUND(AVG(p.amount), 0) AS tb_giao_dich
FROM   payments p
GROUP  BY p.payment_method
ORDER  BY tong_tien DESC;

-- Cau 4 | CB (SELECT) | Liet ke hoc ky, don gia tin chi va so ngay
SELECT semester_id, semester_name, start_date, end_date,
       (end_date - start_date) AS so_ngay,
       tuition_per_credit, is_current
FROM   semesters
ORDER  BY semester_id DESC;

-- Cau 5 | CB (SELECT) | Dem tai khoan hoat dong theo vai tro
SELECT r.role_name, COUNT(u.user_id) AS so_tai_khoan
FROM   roles r
LEFT JOIN user_accounts u ON u.role_id = r.role_id AND u.is_active = TRUE
GROUP  BY r.role_name
ORDER  BY so_tai_khoan DESC, r.role_name;

-- Cau 6 | CB (SELECT) | Thong ke audit_logs theo bang va hanh dong (>= 10)
SELECT table_name, action, COUNT(*) AS so_ban_ghi
FROM   audit_logs
GROUP  BY table_name, action
HAVING COUNT(*) >= 10
ORDER  BY so_ban_ghi DESC;

-- Cau 7 | CB (SELECT) | Top 20 giao dich thanh toan lon nhat
SELECT p.payment_id, t.semester_id, t.student_id, u_sv.full_name AS sinh_vien,
       p.amount, p.payment_method, p.paid_at, u_staff.full_name AS nguoi_thu
FROM   payments p
JOIN   tuitions t            ON t.tuition_id = p.tuition_id
JOIN   students s            ON s.student_id = t.student_id
JOIN   user_accounts u_sv    ON u_sv.user_id = s.user_id
LEFT JOIN user_accounts u_staff ON u_staff.user_id = p.recorded_by
ORDER  BY p.amount DESC, p.payment_id DESC
LIMIT  20;

-- Cau 8 | CB (INSERT) | Them tai khoan thu nghiem staff_temp
INSERT INTO user_accounts (username, password_hash, full_name, email, role_id, is_active)
VALUES ('staff_temp', encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van Tam', 'tam.nv@hust.edu.vn', 5, TRUE);

-- Cau 9 | CB (UPDATE) | Khoa tai khoan staff_temp
UPDATE user_accounts
SET    is_active = FALSE
WHERE  username = 'staff_temp';

-- Cau 10 | CB (DELETE) | Xoa tai khoan thu nghiem staff_temp
DELETE FROM user_accounts
WHERE  username = 'staff_temp';

-- Cau 11 | NC (Subquery) | Hoa don hoc phi cao hon muc TB ky 20241
SELECT t.tuition_id, t.student_id, t.semester_id, t.total_credits, t.total_amount, t.status
FROM   tuitions t
WHERE  t.semester_id = '20241'
  AND  t.total_amount > (
      SELECT AVG(total_amount)
      FROM   tuitions
      WHERE  semester_id = '20241'
  )
ORDER  BY t.total_amount DESC, t.student_id
LIMIT  20;

-- Cau 12 | NC (CTE) | Tong cong no luy ke theo SV (> 0)
WITH debt_by_student AS (
    SELECT t.student_id,
           SUM(t.total_amount) AS tong_phai_dong,
           SUM(t.paid_amount)  AS tong_da_dong,
           SUM(t.total_amount - t.paid_amount) AS tong_no
    FROM   tuitions t
    GROUP  BY t.student_id
)
SELECT d.student_id, u.full_name, d.tong_phai_dong, d.tong_da_dong, d.tong_no
FROM   debt_by_student d
JOIN   students s      ON s.student_id = d.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  d.tong_no > 0
ORDER  BY d.tong_no DESC, d.student_id
LIMIT  20;

-- Cau 13 | NC (View) | Tao view thong ke thu va no theo nganh va ky
CREATE OR REPLACE VIEW vw_cong_finance_by_program AS
SELECT t.semester_id,
       p.program_code,
       p.program_name,
       COUNT(*) AS so_sinh_vien,
       SUM(t.total_amount) AS tong_phai_thu,
       SUM(t.paid_amount)  AS tong_da_thu,
       SUM(t.total_amount - t.paid_amount) AS tong_con_no
FROM   tuitions t
JOIN   students s ON s.student_id = t.student_id
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY t.semester_id, p.program_code, p.program_name;

SELECT * FROM vw_cong_finance_by_program WHERE semester_id = '20241' ORDER BY program_code;

-- Cau 14 | NC (Index) | Tao partial index cho hoa don chua dong du
CREATE INDEX IF NOT EXISTS idx_cong_tuitions_unpaid
    ON tuitions (semester_id, student_id)
    WHERE status IN ('UNPAID', 'PARTIAL');

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'tuitions' AND indexname = 'idx_cong_tuitions_unpaid';

EXPLAIN ANALYZE
SELECT tuition_id, student_id, total_amount, paid_amount
FROM   tuitions
WHERE  status IN ('UNPAID', 'PARTIAL') AND semester_id = '20261';

-- Cau 15 | NC (Function) | Ham tinh tong no hoc phi theo MSSV
CREATE OR REPLACE FUNCTION fn_cong_student_total_debt(p_student_id VARCHAR)
RETURNS BIGINT AS $$
DECLARE
    v_debt BIGINT;
BEGIN
    SELECT COALESCE(SUM(total_amount - paid_amount), 0)::BIGINT INTO v_debt
    FROM   tuitions
    WHERE  student_id = p_student_id;
    RETURN v_debt;
END;
$$ LANGUAGE plpgsql;

SELECT student_id, fn_cong_student_total_debt(student_id) AS tong_no_vnd
FROM   students
WHERE  student_id IN ('202417193', '202410001')
ORDER  BY student_id;

-- Cau 16 | NC (Procedure) | Gia han thoi gian dang ky hoc phan
CREATE OR REPLACE PROCEDURE sp_cong_extend_reg_window(
    p_semester_id VARCHAR,
    p_extra_days  INT
)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE semesters
    SET    reg_end = reg_end + (p_extra_days || ' days')::INTERVAL
    WHERE  semester_id = p_semester_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Semester % not found', p_semester_id;
    END IF;
END;
$$;

CALL sp_cong_extend_reg_window('20261', 7);
SELECT semester_id, reg_start, reg_end FROM semesters WHERE semester_id = '20261';
CALL sp_cong_extend_reg_window('20261', -7);

-- Cau 17 | NC (Trigger) | Chan thanh toan vuot cong no con lai
CREATE OR REPLACE FUNCTION fn_cong_check_payment_not_overpay()
RETURNS TRIGGER AS $$
DECLARE
    v_total BIGINT;
    v_paid  BIGINT;
BEGIN
    SELECT total_amount, paid_amount
    INTO   v_total, v_paid
    FROM   tuitions
    WHERE  tuition_id = NEW.tuition_id;

    IF v_total IS NOT NULL AND (v_paid + NEW.amount) > v_total THEN
        RAISE EXCEPTION 'Payment (%) exceeds remaining debt (%) for tuition_id=%',
            NEW.amount, (v_total - v_paid), NEW.tuition_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_cong_check_payment_limit ON payments;
CREATE TRIGGER trg_cong_check_payment_limit
BEFORE INSERT ON payments
FOR EACH ROW EXECUTE FUNCTION fn_cong_check_payment_not_overpay();

DO $$
DECLARE
    v_tid INT;
BEGIN
    SELECT tuition_id INTO v_tid
    FROM   tuitions
    WHERE  student_id = '202410001' AND semester_id = '20251';

    INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
    VALUES (v_tid, 99999999, 'CASH', 4, 'Test overpay');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Trigger fired as expected: %', SQLERRM;
END $$;

-- Cau 18 | NC (Transaction) | Test ROLLBACK va RAISE EXCEPTION khi thanh toan vuot no
BEGIN;
INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, 500000, 'CASH', 4, 'Test rollback'
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';
SELECT payment_id, amount, note FROM payments WHERE note = 'Test rollback';
ROLLBACK;

DO $$
DECLARE
    v_tid  INT;
    v_debt BIGINT;
    v_amt  BIGINT := 50000000;
BEGIN
    SELECT tuition_id, (total_amount - paid_amount)
    INTO   v_tid, v_debt
    FROM   tuitions
    WHERE  student_id = '202410001' AND semester_id = '20251';

    IF v_amt > v_debt THEN
        RAISE EXCEPTION 'Transaction aborted: payment (%) exceeds remaining debt (%)', v_amt, v_debt;
    END IF;

    INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
    VALUES (v_tid, v_amt, 'CASH', 4, 'Demo tx');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT student_id, semester_id, total_amount, paid_amount, status
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';

-- Cau 19 | NC (Role) | Tao role_cong_cashier va phan quyen thu hoc phi
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_cong_cashier') THEN
        CREATE ROLE role_cong_cashier;
    END IF;
END $$;

GRANT SELECT ON tuitions, semesters, audit_logs TO role_cong_cashier;
GRANT SELECT, INSERT ON payments TO role_cong_cashier;
REVOKE SELECT ON audit_logs FROM role_cong_cashier;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_cong_cashier'
ORDER  BY table_name, privilege_type;

-- Cau 20 | NC (Backup/Restore) | Backup va restore bang semesters sang CSDL kiemtra
-- Chay tren PowerShell:
--   pg_dump -U postgres -d academic_mgmt -t semesters -f semesters_backup.sql
--   psql -U postgres -d kiemtra -f semesters_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS semesters_restored FROM semesters;"
SELECT COUNT(*) AS semesters_source_count FROM semesters;
