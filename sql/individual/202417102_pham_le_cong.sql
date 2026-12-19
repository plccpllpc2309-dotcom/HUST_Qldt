-- =====================================================================
--  DANH SÁCH 20 CÂU LỆNH CÁ NHÂN — PHẠM LÊ CÔNG (MSSV: 202417102)
--  Phân hệ phụ trách: Học kỳ, Học phí, Thanh toán công nợ,
--  Tài khoản, Phân quyền & Nhật ký hệ thống (Audit Logs)
--  (10 câu Cơ bản: 7 SELECT + 3 INSERT/UPDATE/DELETE; 10 câu Nâng cao đủ 10 kỹ thuật)
-- =====================================================================

-- =====================================================================
--  PHẦN 1 — 10 CÂU CƠ BẢN (CB)
-- =====================================================================

-- Câu 1 | Loại: CB (SELECT) | Yêu cầu: Liệt kê danh sách tất cả các học kỳ trong hệ thống theo thứ tự mã học kỳ giảm dần.
SELECT semester_id, semester_name, start_date, end_date, tuition_per_credit
FROM   semesters
ORDER  BY semester_id DESC;

-- Câu 2 | Loại: CB (SELECT) | Yêu cầu: Liệt kê 10 hóa đơn học phí chưa đóng đủ có số tiền phải đóng cao nhất trong học kỳ 20251.
SELECT tuition_id, student_id, total_amount, paid_amount, status
FROM   tuitions
WHERE  semester_id = '20251' AND status <> 'PAID'
ORDER  BY total_amount DESC
LIMIT  10;

-- Câu 3 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng hóa đơn, tổng học phí phải thu và tổng học phí đã thu theo từng học kỳ.
SELECT semester_id,
       COUNT(*) AS so_hoa_don,
       SUM(total_amount) AS tong_phai_thu,
       SUM(paid_amount) AS tong_da_thu
FROM   tuitions
GROUP  BY semester_id
ORDER  BY semester_id DESC;

-- Câu 4 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng giao dịch và tổng số tiền học phí thu được theo từng phương thức thanh toán.
SELECT payment_method,
       COUNT(*) AS so_giao_dich,
       SUM(amount) AS tong_tien
FROM   payments
GROUP  BY payment_method
ORDER  BY tong_tien DESC;

-- Câu 5 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng tài khoản đang hoạt động theo từng vai trò trong hệ thống.
SELECT r.role_name, COUNT(u.user_id) AS so_tai_khoan
FROM   roles r
JOIN   user_accounts u ON u.role_id = r.role_id
WHERE  u.is_active = TRUE
GROUP  BY r.role_name
ORDER  BY so_tai_khoan DESC;

-- Câu 6 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng bản ghi nhật ký hệ thống theo từng bảng và loại thao tác, chỉ lấy các nhóm có từ 10 bản ghi trở lên.
SELECT table_name, action, COUNT(*) AS so_ban_ghi
FROM   audit_logs
GROUP  BY table_name, action
HAVING COUNT(*) >= 10
ORDER  BY so_ban_ghi DESC;

-- Câu 7 | Loại: CB (SELECT) | Yêu cầu: Liệt kê 10 giao dịch thanh toán học phí có giá trị lớn nhất kèm mã sinh viên và học kỳ.
SELECT p.payment_id, t.student_id, t.semester_id, p.amount, p.payment_method
FROM   payments p
JOIN   tuitions t ON t.tuition_id = p.tuition_id
ORDER  BY p.amount DESC
LIMIT  10;

-- Câu 8 | Loại: CB (INSERT) | Yêu cầu: Thêm một tài khoản thử nghiệm mới cho nhân viên phòng tài chính vào danh sách tài khoản.
INSERT INTO user_accounts (username, password_hash, full_name, email, role_id)
VALUES ('staff_temp', '123456', 'Nguyen Van Tam', 'tam.nv@hust.edu.vn', 5);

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

-- Câu 11 | Loại: NC - Truy vấn lồng (Subquery) [Nhóm A] | Yêu cầu: Tìm 15 hóa đơn học phí trong học kỳ 20251 đã có ít nhất một giao dịch thanh toán.
SELECT tuition_id, student_id, total_amount, paid_amount
FROM   tuitions
WHERE  semester_id = '20251'
  AND  tuition_id IN (SELECT tuition_id FROM payments)
ORDER  BY tuition_id
LIMIT  15;

-- Câu 12 | Loại: NC - CTE (WITH) [Nhóm A] | Yêu cầu: Dùng truy vấn tạm để tính tổng công nợ học phí của từng sinh viên và liệt kê 15 sinh viên nợ nhiều nhất.
WITH no_sv AS (
    SELECT student_id, SUM(total_amount - paid_amount) AS tong_no
    FROM   tuitions
    GROUP  BY student_id
)
SELECT student_id, tong_no
FROM   no_sv
WHERE  tong_no > 0
ORDER  BY tong_no DESC
LIMIT  15;

-- Câu 13 | Loại: NC - View [Nhóm A] | Yêu cầu: Tạo khung nhìn thống kê tổng số hóa đơn, tổng phải thu và tổng còn nợ học phí theo từng học kỳ rồi truy vấn kiểm tra.
CREATE OR REPLACE VIEW vw_cong_tuition_sem AS
SELECT semester_id,
       COUNT(*) AS so_hoa_don,
       SUM(total_amount) AS tong_phai_thu,
       SUM(total_amount - paid_amount) AS tong_con_no
FROM   tuitions
GROUP  BY semester_id;

SELECT * FROM vw_cong_tuition_sem ORDER BY semester_id DESC;

-- Câu 14 | Loại: NC - Index [Nhóm A] | Yêu cầu: Tạo chỉ mục trên cột phương thức thanh toán của bảng giao dịch thanh toán, kiểm tra chỉ mục vừa tạo và xem kế hoạch thực thi truy vấn lọc theo phương thức thanh toán.
CREATE INDEX IF NOT EXISTS idx_cong_payment_method
    ON payments (payment_method);

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'payments' AND indexname = 'idx_cong_payment_method';

EXPLAIN
SELECT payment_id, tuition_id, amount
FROM   payments
WHERE  payment_method = 'ONLINE';

-- Câu 15 | Loại: NC - Function [Nhóm B] | Yêu cầu: Viết hàm nhận mã sinh viên để trả về tổng số tiền học phí còn nợ của sinh viên đó rồi gọi hàm kiểm tra.
CREATE OR REPLACE FUNCTION fn_cong_student_debt(p_student_id VARCHAR)
RETURNS BIGINT AS $$
DECLARE
    v_debt BIGINT;
BEGIN
    SELECT COALESCE(SUM(total_amount - paid_amount), 0)::BIGINT
    INTO   v_debt
    FROM   tuitions
    WHERE  student_id = p_student_id;
    RETURN v_debt;
END;
$$ LANGUAGE plpgsql;

SELECT fn_cong_student_debt('202410001') AS tong_no;

-- Câu 16 | Loại: NC - Procedure [Nhóm B] | Yêu cầu: Viết thủ tục cập nhật đơn giá mỗi tín chỉ của một học kỳ, gọi thủ tục kiểm tra kết quả rồi khôi phục đơn giá gốc.
CREATE OR REPLACE PROCEDURE sp_cong_set_rate(p_semester_id VARCHAR, p_rate BIGINT)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE semesters
    SET    tuition_per_credit = p_rate
    WHERE  semester_id = p_semester_id;
END;
$$;

CALL sp_cong_set_rate('20261', 850000);
SELECT semester_id, tuition_per_credit FROM semesters WHERE semester_id = '20261';
CALL sp_cong_set_rate('20261', 800000);

-- Câu 17 | Loại: NC - Trigger [Nhóm B] | Yêu cầu: Tạo bộ kích hoạt ngăn không cho cập nhật đơn giá tín chỉ của học kỳ nhỏ hơn 500000 đồng và chạy minh chứng khi bị chặn.
CREATE OR REPLACE FUNCTION fn_cong_check_rate()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW.tuition_per_credit < 500000 THEN
        RAISE EXCEPTION 'Don gia tin chi phai tu 500000 tro len';
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_cong_check_rate ON semesters;
CREATE TRIGGER trg_cong_check_rate
BEFORE UPDATE ON semesters
FOR EACH ROW EXECUTE FUNCTION fn_cong_check_rate();

DO $$
BEGIN
    UPDATE semesters SET tuition_per_credit = 100000 WHERE semester_id = '20261';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Trigger da chan: %', SQLERRM;
END $$;

-- Câu 18 | Loại: NC - Transaction [Nhóm B] | Yêu cầu: Thực hiện giao dịch cập nhật đơn giá tín chỉ thành công, giao dịch thử cập nhật rồi hủy bỏ và minh họa hủy giao dịch khi đơn giá không hợp lệ.
BEGIN;
UPDATE semesters SET tuition_per_credit = 800000 WHERE semester_id = '20261';
COMMIT;

BEGIN;
UPDATE semesters SET tuition_per_credit = 999000 WHERE semester_id = '20261';
ROLLBACK;

DO $$
DECLARE
    v_rate BIGINT := -100000;
BEGIN
    IF v_rate <= 0 THEN
        RAISE EXCEPTION 'Don gia khong hop le, huy giao dich';
    END IF;
    UPDATE semesters SET tuition_per_credit = v_rate WHERE semester_id = '20261';
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Da huy giao dich: %', SQLERRM;
END $$;

SELECT semester_id, tuition_per_credit FROM semesters WHERE semester_id = '20261';

-- Câu 19 | Loại: NC - Role/Permission [Nhóm B] | Yêu cầu: Tạo vai trò thu ngân, cấp quyền xem học phí và thêm thanh toán, thu hồi quyền thêm thanh toán và kiểm tra lại danh sách quyền.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_cong_cashier') THEN
        CREATE ROLE role_cong_cashier;
    END IF;
END $$;

GRANT SELECT ON tuitions, payments TO role_cong_cashier;
GRANT INSERT ON payments TO role_cong_cashier;
REVOKE INSERT ON payments FROM role_cong_cashier;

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
