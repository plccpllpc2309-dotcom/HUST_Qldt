-- =====================================================================
--  DANH SÁCH 20 CÂU LỆNH CÁ NHÂN — PHẠM LÊ CÔNG (MSSV: 202417102)
--  Phân hệ phụ trách: Học kỳ, Học phí, Thanh toán công nợ,
--  Tài khoản, Phân quyền & Nhật ký hệ thống (Audit Logs)
--  (10 câu Cơ bản: 7 SELECT + 3 INSERT/UPDATE/DELETE; 10 câu Nâng cao đủ 10 kỹ thuật)
-- =====================================================================

-- =====================================================================
--  PHẦN 1 — 10 CÂU CƠ BẢN (CB)
-- =====================================================================

-- Câu 1 | Loại: CB (SELECT) | Yêu cầu: Liệt kê các hóa đơn học phí còn nợ trong học kỳ 20251 kèm họ tên sinh viên và số tiền còn thiếu, sắp xếp giảm dần theo số nợ.
SELECT t.tuition_id, t.student_id, u.full_name, t.total_credits,
       t.total_amount, t.paid_amount, (t.total_amount - t.paid_amount) AS con_no, t.status
FROM   tuitions t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.semester_id = '20251'
  AND  t.status IN ('UNPAID', 'PARTIAL')
ORDER  BY con_no DESC, t.student_id;

-- Câu 2 | Loại: CB (SELECT) | Yêu cầu: Thống kê tổng số tiền học phí phải thu, đã thu và còn nợ theo từng học kỳ.
SELECT t.semester_id,
       COUNT(*) AS so_hoa_don,
       SUM(t.total_amount) AS tong_phai_thu,
       SUM(t.paid_amount)  AS tong_da_thu,
       SUM(t.total_amount - t.paid_amount) AS tong_con_no
FROM   tuitions t
GROUP  BY t.semester_id
ORDER  BY t.semester_id DESC;

-- Câu 3 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng giao dịch, tổng số tiền và giá trị trung bình thanh toán theo từng phương thức thanh toán.
SELECT p.payment_method, COUNT(*) AS so_giao_dich, SUM(p.amount) AS tong_tien, ROUND(AVG(p.amount), 0) AS tb_giao_dich
FROM   payments p
GROUP  BY p.payment_method
ORDER  BY tong_tien DESC;

-- Câu 4 | Loại: CB (SELECT) | Yêu cầu: Liệt kê danh sách các học kỳ trong hệ thống kèm đơn giá mỗi tín chỉ và thời lượng kỳ học tính theo số ngày.
SELECT semester_id, semester_name, start_date, end_date,
       (end_date - start_date) AS so_ngay,
       tuition_per_credit, is_current
FROM   semesters
ORDER  BY semester_id DESC;

-- Câu 5 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng tài khoản người dùng đang hoạt động theo từng vai trò.
SELECT r.role_name, COUNT(u.user_id) AS so_tai_khoan
FROM   roles r
LEFT JOIN user_accounts u ON u.role_id = r.role_id AND u.is_active = TRUE
GROUP  BY r.role_name
ORDER  BY so_tai_khoan DESC, r.role_name;

-- Câu 6 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng bản ghi nhật ký kiểm toán theo từng bảng và loại thao tác, chỉ giữ các nhóm có từ 10 bản ghi trở lên.
SELECT table_name, action, COUNT(*) AS so_ban_ghi
FROM   audit_logs
GROUP  BY table_name, action
HAVING COUNT(*) >= 10
ORDER  BY so_ban_ghi DESC;

-- Câu 7 | Loại: CB (SELECT) | Yêu cầu: Hiển thị 20 giao dịch thanh toán học phí có giá trị lớn nhất kèm họ tên sinh viên, học kỳ và người thu ngân ghi nhận.
SELECT p.payment_id, t.semester_id, t.student_id, u_sv.full_name AS sinh_vien,
       p.amount, p.payment_method, p.paid_at, u_staff.full_name AS nguoi_thu
FROM   payments p
JOIN   tuitions t            ON t.tuition_id = p.tuition_id
JOIN   students s            ON s.student_id = t.student_id
JOIN   user_accounts u_sv    ON u_sv.user_id = s.user_id
LEFT JOIN user_accounts u_staff ON u_staff.user_id = p.recorded_by
ORDER  BY p.amount DESC, p.payment_id DESC
LIMIT  20;

-- Câu 8 | Loại: CB (INSERT) | Yêu cầu: Thêm một tài khoản thử nghiệm mới cho nhân viên phòng tài chính vào danh sách tài khoản.
INSERT INTO user_accounts (username, password_hash, full_name, email, role_id, is_active)
VALUES ('staff_temp', encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van Tam', 'tam.nv@hust.edu.vn', 5, TRUE);

-- Câu 9 | Loại: CB (UPDATE) | Yêu cầu: Khóa tạm thời tài khoản thử nghiệm vừa tạo bằng cách chuyển sang trạng thái ngừng hoạt động.
UPDATE user_accounts
SET    is_active = FALSE
WHERE  username = 'staff_temp';

-- Câu 10 | Loại: CB (DELETE) | Yêu cầu: Xóa tài khoản thử nghiệm vừa tạo để giữ nguyên dữ liệu chuẩn.
DELETE FROM user_accounts
WHERE  username = 'staff_temp';

-- =====================================================================
--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
-- =====================================================================

-- Câu 11 | Loại: NC - Truy vấn lồng (Subquery) [Nhóm A] | Yêu cầu: Tìm các hóa đơn học phí có tổng số tiền phải đóng cao hơn mức học phí trung bình của học kỳ 20241.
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

-- Câu 12 | Loại: NC - CTE (WITH) [Nhóm A] | Yêu cầu: Tổng hợp công nợ học phí lũy kế qua tất cả các học kỳ của từng sinh viên và liệt kê những sinh viên còn nợ.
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

-- Câu 13 | Loại: NC - View [Nhóm A] | Yêu cầu: Tạo khung nhìn thống kê tổng thu và tổng nợ học phí theo từng chương trình đào tạo và học kỳ rồi truy vấn kiểm tra.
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

-- Câu 14 | Loại: NC - Index [Nhóm A] | Yêu cầu: Tạo chỉ mục bán phần hỗ trợ tra cứu nhanh các hóa đơn học phí chưa đóng đủ theo học kỳ và sinh viên, kiểm tra chỉ mục và xem kế hoạch thực thi.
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

-- Câu 15 | Loại: NC - Function [Nhóm B] | Yêu cầu: Viết hàm nhận mã sinh viên để trả về tổng số tiền học phí còn nợ trên tất cả các học kỳ rồi gọi kiểm tra.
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

-- Câu 16 | Loại: NC - Procedure [Nhóm B] | Yêu cầu: Viết thủ tục gia hạn thời điểm kết thúc đăng ký học phần thêm số ngày chỉ định, gọi thực thi kiểm tra rồi khôi phục giá trị gốc.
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

-- Câu 17 | Loại: NC - Trigger [Nhóm B] | Yêu cầu: Tạo bộ kích hoạt ngăn chặn việc ghi nhận thanh toán vượt quá công nợ còn lại của hóa đơn học phí và chạy minh chứng khi bị chặn.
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

-- Câu 18 | Loại: NC - Transaction [Nhóm B] | Yêu cầu: Thực hiện giao dịch thử ghi nhận thanh toán rồi hủy bỏ, đồng thời minh họa hủy giao dịch khi số tiền thanh toán vượt quá số nợ còn lại.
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

-- Câu 19 | Loại: NC - Role/Permission [Nhóm B] | Yêu cầu: Tạo vai trò thu ngân, cấp quyền xem học phí, học kỳ và xem, thêm thanh toán, tạm cấp rồi thu hồi quyền xem nhật ký hệ thống và kiểm tra lại quyền.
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

-- Câu 20 | Loại: NC - Backup/Restore [Nhóm B] | Yêu cầu: Sao lưu bảng danh mục học kỳ không có khóa ngoại sang tệp, khôi phục sang cơ sở dữ liệu kiểm tra và đối chiếu số dòng.
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t semesters -f semesters_backup.sql
--   psql -U postgres -d kiemtra -f semesters_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS semesters_restored FROM semesters;"
SELECT COUNT(*) AS semesters_source_count FROM semesters;
