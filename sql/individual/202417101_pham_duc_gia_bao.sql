-- =====================================================================
--  DANH SÁCH 20 CÂU LỆNH CÁ NHÂN — PHẠM ĐỨC GIA BẢO (MSSV: 202417101)
--  Phân hệ phụ trách: Chương trình đào tạo, Sinh viên, Giảng viên,
--  Đăng ký học phần, Điểm số & GPA/CPA
--  (10 câu Cơ bản: 7 SELECT + 3 INSERT/UPDATE/DELETE; 10 câu Nâng cao đủ 10 kỹ thuật)
-- =====================================================================

-- =====================================================================
--  PHẦN 1 — 10 CÂU CƠ BẢN (CB)
-- =====================================================================

-- Câu 1 | Loại: CB (SELECT) | Yêu cầu: Liệt kê danh sách sinh viên khóa K69 thuộc ngành Global ICT (IT-E7), gồm MSSV, họ tên, ngày sinh, giới tính và trạng thái học vụ.
SELECT s.student_id, u.full_name, s.dob, s.gender, s.academic_status, p.program_code
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
WHERE  s.cohort = 'K69'
  AND  p.program_code = 'IT-E7'
ORDER  BY s.student_id;

-- Câu 2 | Loại: CB (SELECT) | Yêu cầu: Đếm số lượng sinh viên đang theo học theo từng chương trình đào tạo và từng khóa (cohort).
SELECT p.program_code, p.program_name, s.cohort, COUNT(*) AS so_sinh_vien
FROM   students s
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY p.program_code, p.program_name, s.cohort
ORDER  BY p.program_code, s.cohort;

-- Câu 3 | Loại: CB (SELECT) | Yêu cầu: Liệt kê các lượt đăng ký học phần còn hiệu lực (REGISTERED) trong học kỳ 20261 kèm tên sinh viên, mã lớp và mã học phần.
SELECT r.registration_id, r.student_id, u.full_name, cs.section_code, cs.course_id, r.registered_at
FROM   registrations r
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
JOIN   class_sections cs ON cs.section_id = r.section_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
ORDER  BY r.registration_id
LIMIT  30;

-- Câu 4 | Loại: CB (SELECT) | Yêu cầu: Tính điểm trung bình tổng kết (thang 10) và số sinh viên đạt điểm A hoặc A+ của từng học phần trong học kỳ 20241.
SELECT cs.course_id, c.course_name,
       COUNT(*) AS so_sv_co_diem,
       ROUND(AVG(g.total_score), 2) AS diem_tb,
       COUNT(*) FILTER (WHERE g.letter_grade IN ('A', 'A+')) AS so_diem_a
FROM   grades g
JOIN   registrations r   ON r.registration_id = g.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   courses c         ON c.course_id       = cs.course_id
WHERE  cs.semester_id = '20241'
  AND  g.status = 'LOCKED'
GROUP  BY cs.course_id, c.course_name
ORDER  BY diem_tb DESC;

-- Câu 5 | Loại: CB (SELECT) | Yêu cầu: Liệt kê các giảng viên có từ 2 lớp học phần trở lên được phân công giảng dạy (dùng GROUP BY và HAVING).
SELECT l.lecturer_id, u.full_name, l.title, f.faculty_code, COUNT(cs.section_id) AS so_lop_day
FROM   lecturers l
JOIN   user_accounts u   ON u.user_id    = l.user_id
JOIN   faculties f       ON f.faculty_id = l.faculty_id
JOIN   class_sections cs ON cs.lecturer_id = l.lecturer_id
GROUP  BY l.lecturer_id, u.full_name, l.title, f.faculty_code
HAVING COUNT(cs.section_id) >= 2
ORDER  BY so_lop_day DESC, l.lecturer_id;

-- Câu 6 | Loại: CB (SELECT) | Yêu cầu: Tìm top 10 sinh viên có điểm tổng kết cao nhất ở học phần 'IT3292' trong các học kỳ đã khóa điểm.
SELECT r.student_id, u.full_name, cs.semester_id, g.midterm_score, g.final_score, g.total_score, g.letter_grade
FROM   grades g
JOIN   registrations r   ON r.registration_id = g.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   students s        ON s.student_id      = r.student_id
JOIN   user_accounts u   ON u.user_id         = s.user_id
WHERE  cs.course_id = 'IT3292'
  AND  g.status = 'LOCKED'
ORDER  BY g.total_score DESC, g.final_score DESC
LIMIT  10;

-- Câu 7 | Loại: CB (SELECT) | Yêu cầu: Thống kê tổng số tín chỉ đang đăng ký của từng sinh viên trong học kỳ 20261 và chỉ hiển thị những sinh viên đăng ký từ 3 tín chỉ trở lên.
SELECT r.student_id, u.full_name, SUM(c.credits) AS tong_tin_chi, COUNT(*) AS so_mon
FROM   registrations r
JOIN   class_sections cs ON cs.section_id = r.section_id
JOIN   courses c         ON c.course_id   = cs.course_id
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
GROUP  BY r.student_id, u.full_name
HAVING SUM(c.credits) >= 3
ORDER  BY tong_tin_chi DESC, r.student_id
LIMIT  30;

-- Câu 8 | Loại: CB (INSERT) | Yêu cầu: Ghi nhận một lượt đăng ký thử nghiệm cho sinh viên '202417102' vào lớp mở '104' hoặc '102' (chọn lớp 106 - IT3283 trong học kỳ 20261).
INSERT INTO registrations (student_id, section_id, status)
VALUES ('202417102', 106, 'REGISTERED');

-- Câu 9 | Loại: CB (UPDATE) | Yêu cầu: Cập nhật trạng thái lượt đăng ký thử nghiệm của sinh viên '202417102' ở lớp 106 sang 'DROPPED'.
UPDATE registrations
SET    status = 'DROPPED'
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'REGISTERED';

-- Câu 10 | Loại: CB (DELETE) | Yêu cầu: Xóa bản ghi đăng ký thử nghiệm của sinh viên '202417102' ở lớp 106 (đã DROPPED) khỏi bảng registrations.
DELETE FROM registrations
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'DROPPED';

-- =====================================================================
--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
-- =====================================================================

-- Câu 11 | Loại: NC - Truy vấn lồng (Subquery) [Nhóm A] | Yêu cầu: Tìm danh sách các sinh viên chưa đăng ký bất kỳ lớp học phần nào trong học kỳ 20261.
SELECT s.student_id, u.full_name, p.program_code, s.cohort
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
WHERE  s.student_id NOT IN (
    SELECT r.student_id
    FROM   registrations r
    JOIN   class_sections cs ON cs.section_id = r.section_id
    WHERE  cs.semester_id = '20261'
      AND  r.status = 'REGISTERED'
)
ORDER  BY s.student_id
LIMIT  30;

-- Câu 12 | Loại: NC - CTE (WITH) [Nhóm A] | Yêu cầu: Dùng CTE tính GPA học kỳ 20241 của từng sinh viên và liệt kê top 15 sinh viên có GPA cao nhất từ 3.20 trở lên.
WITH gpa_20241 AS (
    SELECT r.student_id,
           SUM(c.credits) AS tong_tin_chi,
           ROUND(SUM(g.grade_point * c.credits) / NULLIF(SUM(c.credits), 0), 2) AS gpa
    FROM   registrations r
    JOIN   class_sections cs ON cs.section_id     = r.section_id
    JOIN   courses c         ON c.course_id       = cs.course_id
    JOIN   grades g          ON g.registration_id = r.registration_id
    WHERE  cs.semester_id = '20241'
      AND  r.status = 'REGISTERED'
      AND  g.status = 'LOCKED'
      AND  g.grade_point IS NOT NULL
    GROUP  BY r.student_id
)
SELECT t.student_id, u.full_name, t.tong_tin_chi, t.gpa
FROM   gpa_20241 t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.gpa >= 3.20
ORDER  BY t.gpa DESC, t.student_id
LIMIT  15;

-- Câu 13 | Loại: NC - View [Nhóm A] | Yêu cầu: Tạo view vw_bao_student_debt_credits liệt kê số tín chỉ đang nợ (điểm F đã khóa) của từng sinh viên, rồi truy vấn những sinh viên có nợ tín chỉ.
CREATE OR REPLACE VIEW vw_bao_student_debt_credits AS
SELECT s.student_id,
       u.full_name,
       p.program_code,
       COALESCE(SUM(c.credits), 0)::INT AS tin_chi_no
FROM   students s
JOIN   user_accounts u      ON u.user_id    = s.user_id
JOIN   programs p           ON p.program_id = s.program_id
LEFT JOIN registrations r   ON r.student_id = s.student_id AND r.status = 'REGISTERED'
LEFT JOIN grades g          ON g.registration_id = r.registration_id AND g.status = 'LOCKED' AND g.letter_grade = 'F'
LEFT JOIN class_sections cs ON cs.section_id = r.section_id AND g.grade_id IS NOT NULL
LEFT JOIN courses c         ON c.course_id   = cs.course_id
GROUP  BY s.student_id, u.full_name, p.program_code;

SELECT * FROM vw_bao_student_debt_credits WHERE tin_chi_no > 0 ORDER BY tin_chi_no DESC, student_id LIMIT 20;

-- Câu 14 | Loại: NC - Index [Nhóm A] | Yêu cầu: Tạo partial index idx_bao_grades_locked_letter trên bảng grades(letter_grade) WHERE status = 'LOCKED', kiểm tra trong pg_indexes và đo kế hoạch thực thi bằng EXPLAIN ANALYZE.
CREATE INDEX IF NOT EXISTS idx_bao_grades_locked_letter
    ON grades (letter_grade)
    WHERE status = 'LOCKED';

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'grades' AND indexname = 'idx_bao_grades_locked_letter';

EXPLAIN ANALYZE
SELECT COUNT(*) FROM grades WHERE status = 'LOCKED' AND letter_grade = 'F';

-- Câu 15 | Loại: NC - Function [Nhóm B] | Yêu cầu: Viết hàm fn_bao_get_student_cpa(p_student_id) nhận MSSV làm tham số, trả về điểm CPA tích lũy hiện tại của sinh viên đó và gọi kiểm tra.
CREATE OR REPLACE FUNCTION fn_bao_get_student_cpa(p_student_id VARCHAR)
RETURNS NUMERIC(3,2) AS $$
DECLARE
    v_cpa NUMERIC(3,2);
BEGIN
    SELECT cpa INTO v_cpa
    FROM   vw_student_cpa
    WHERE  student_id = p_student_id;
    RETURN COALESCE(v_cpa, 0.00);
END;
$$ LANGUAGE plpgsql;

SELECT s.student_id, fn_bao_get_student_cpa(s.student_id) AS cpa_hien_tai
FROM   students s
WHERE  s.student_id IN ('202417193', '202417101', '202417102', '202410002')
ORDER  BY s.student_id;

-- Câu 16 | Loại: NC - Procedure [Nhóm B] | Yêu cầu: Viết stored procedure sp_bao_update_student_credit_limit(p_student_id, p_new_limit) cập nhật giới hạn tín chỉ đăng ký cho sinh viên (kiểm tra trong khoảng 12..28), gọi bằng CALL và kiểm tra kết quả rồi khôi phục.
CREATE OR REPLACE PROCEDURE sp_bao_update_student_credit_limit(
    p_student_id VARCHAR,
    p_new_limit  INT
)
LANGUAGE plpgsql AS $$
BEGIN
    IF p_new_limit < 12 OR p_new_limit > 28 THEN
        RAISE EXCEPTION 'Credit limit (%) must be between 12 and 28', p_new_limit;
    END IF;
    UPDATE students
    SET    max_credits_allowed = p_new_limit
    WHERE  student_id = p_student_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Student % not found', p_student_id;
    END IF;
END;
$$;

CALL sp_bao_update_student_credit_limit('202417102', 26);
SELECT student_id, max_credits_allowed FROM students WHERE student_id = '202417102';
CALL sp_bao_update_student_credit_limit('202417102', 24);

-- Câu 17 | Loại: NC - Trigger [Nhóm B] | Yêu cầu: Tạo trigger trg_bao_prevent_dismissed_reg trên registrations chặn sinh viên có academic_status = 'DISMISSED' đăng ký lớp mới và chạy khối lệnh minh họa trigger kích hoạt.
CREATE OR REPLACE FUNCTION fn_bao_check_student_active_reg()
RETURNS TRIGGER AS $$
DECLARE
    v_status VARCHAR(20);
BEGIN
    SELECT academic_status INTO v_status
    FROM   students
    WHERE  student_id = NEW.student_id;

    IF v_status = 'DISMISSED' THEN
        RAISE EXCEPTION 'Student % is DISMISSED and cannot register for classes', NEW.student_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_bao_prevent_dismissed_reg ON registrations;
CREATE TRIGGER trg_bao_prevent_dismissed_reg
BEFORE INSERT ON registrations
FOR EACH ROW
WHEN (NEW.status = 'REGISTERED')
EXECUTE FUNCTION fn_bao_check_student_active_reg();

DO $$
BEGIN
    UPDATE students SET academic_status = 'DISMISSED' WHERE student_id = '202417102';
    BEGIN
        INSERT INTO registrations (student_id, section_id, status) VALUES ('202417102', 106, 'REGISTERED');
    EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Trigger fired as expected: %', SQLERRM;
    END;
    UPDATE students SET academic_status = 'ACTIVE' WHERE student_id = '202417102';
END $$;

-- Câu 18 | Loại: NC - Transaction [Nhóm B] | Yêu cầu: Viết giao dịch cập nhật điểm nháp và hủy bằng ROLLBACK, đồng thời minh họa kiểm tra điều kiện trong khối DO dùng RAISE EXCEPTION khi điểm vượt thang 10.
BEGIN;
UPDATE grades SET final_score = 9.0 WHERE registration_id = 13;
SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;
ROLLBACK;

DO $$
DECLARE
    v_score NUMERIC := 11.5;
BEGIN
    IF v_score < 0 OR v_score > 10 THEN
        RAISE EXCEPTION 'Transaction aborted: score (%) out of valid range [0, 10]', v_score;
    END IF;
    UPDATE grades SET final_score = v_score WHERE registration_id = 13;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;

-- Câu 19 | Loại: NC - Role/Permission [Nhóm B] | Yêu cầu: Tạo role role_bao_grader, cấp quyền SELECT trên vw_student_transcript và grades, cấp quyền UPDATE trên các cột điểm thành phần của grades và tạm cấp DELETE trên grades rồi thu hồi quyền DELETE, sau đó kiểm tra lại bằng information_schema.role_table_grants và information_schema.column_privileges.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_bao_grader') THEN
        CREATE ROLE role_bao_grader;
    END IF;
END $$;

GRANT SELECT ON vw_student_transcript, grades TO role_bao_grader;
GRANT UPDATE (midterm_score, final_score, status) ON grades TO role_bao_grader;
GRANT DELETE ON grades TO role_bao_grader;
REVOKE DELETE ON grades FROM role_bao_grader;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_bao_grader'
ORDER  BY table_name, privilege_type;

SELECT grantee, table_name, column_name, privilege_type
FROM   information_schema.column_privileges
WHERE  grantee = 'role_bao_grader' AND table_name = 'grades'
ORDER  BY column_name, privilege_type;

-- Câu 20 | Loại: NC - Backup/Restore [Nhóm B] | Yêu cầu: Sao lưu bảng danh mục không khóa ngoại 'faculties' từ CSDL academic_mgmt ra file faculties_backup.sql, khôi phục vào CSDL rỗng 'kiemtra' và kiểm tra lại số dòng.
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t faculties -f faculties_backup.sql
--   psql -U postgres -d kiemtra -f faculties_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS faculties_restored FROM faculties;"
SELECT COUNT(*) AS faculties_source_count FROM faculties;
