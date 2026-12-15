-- =====================================================================
--  DANH SÁCH 20 CÂU LỆNH CÁ NHÂN — BÙI ĐỨC SƠN (MSSV: 202417193)
--  Phân hệ phụ trách: Học phần, Chương trình đào tạo, Tiên quyết, Phòng học,
--  Lớp học phần & Thời khóa biểu
--  (10 câu Cơ bản: 7 SELECT + 3 INSERT/UPDATE/DELETE; 10 câu Nâng cao đủ 10 kỹ thuật)
-- =====================================================================

-- =====================================================================
--  PHẦN 1 — 10 CÂU CƠ BẢN (CB)
-- =====================================================================

-- Câu 1 | Loại: CB (SELECT) | Yêu cầu: Liệt kê các học phần có từ 3 tín chỉ trở lên kèm tên khoa/viện quản lý, sắp xếp giảm dần theo số tín chỉ và tăng dần theo mã học phần.
SELECT c.course_id, c.course_name, c.credits, c.midterm_weight, c.final_weight, f.faculty_name
FROM   courses c
JOIN   faculties f ON f.faculty_id = c.faculty_id
WHERE  c.credits >= 3
ORDER  BY c.credits DESC, c.course_id ASC;

-- Câu 2 | Loại: CB (SELECT) | Yêu cầu: Hiển thị khung chương trình đào tạo ngành Global ICT (IT-E7) gồm kỳ học khuyến nghị, mã học phần, tên học phần, số tín chỉ và loại bắt buộc/tự chọn.
SELECT cu.recommended_term, c.course_id, c.course_name, c.credits, cu.is_mandatory
FROM   curricula cu
JOIN   programs p ON p.program_id = cu.program_id
JOIN   courses c  ON c.course_id  = cu.course_id
WHERE  p.program_code = 'IT-E7'
ORDER  BY cu.recommended_term, c.course_id;

-- Câu 3 | Loại: CB (SELECT) | Yêu cầu: Liệt kê danh sách các học phần có điều kiện tiên quyết, kèm tên học phần và tên học phần tiên quyết tương ứng.
SELECT cp.course_id, c1.course_name AS mon_hoc, cp.prereq_course_id, c2.course_name AS mon_tien_quyet
FROM   course_prerequisites cp
JOIN   courses c1 ON c1.course_id = cp.course_id
JOIN   courses c2 ON c2.course_id = cp.prereq_course_id
ORDER  BY cp.course_id, cp.prereq_course_id;

-- Câu 4 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng phòng học và tổng sức chứa theo từng tòa nhà, sắp xếp theo tổng sức chứa giảm dần.
SELECT building, COUNT(*) AS so_phong, SUM(capacity) AS tong_suc_chua, MAX(capacity) AS suc_chua_lon_nhat
FROM   rooms
GROUP  BY building
ORDER  BY tong_suc_chua DESC;

-- Câu 5 | Loại: CB (SELECT) | Yêu cầu: Thống kê số lượng lớp học phần đã mở theo từng học kỳ và từng trạng thái (OPEN, CLOSED, CANCELLED).
SELECT cs.semester_id, cs.status, COUNT(*) AS so_lop, SUM(cs.max_capacity) AS tong_chi_tieu
FROM   class_sections cs
GROUP  BY cs.semester_id, cs.status
ORDER  BY cs.semester_id DESC, cs.status;

-- Câu 6 | Loại: CB (SELECT) | Yêu cầu: Liệt kê các phòng học được sử dụng từ 3 lớp học phần trở lên trong toàn hệ thống (dùng GROUP BY và HAVING).
SELECT r.room_id, r.building, r.capacity, COUNT(cs.section_id) AS so_lop_su_dung
FROM   rooms r
JOIN   class_sections cs ON cs.room_id = r.room_id
GROUP  BY r.room_id, r.building, r.capacity
HAVING COUNT(cs.section_id) >= 3
ORDER  BY so_lop_su_dung DESC, r.room_id;

-- Câu 7 | Loại: CB (SELECT) | Yêu cầu: Xem thời khóa biểu chi tiết các lớp đang mở (OPEN) trong học kỳ 20261 gồm mã lớp, mã học phần, thứ, tiết học, phòng học và giảng viên phụ trách.
SELECT cs.section_id, cs.section_code, cs.course_id, c.course_name,
       sc.day_of_week, sc.start_period, sc.end_period, cs.room_id, u.full_name AS giang_vien
FROM   class_sections cs
JOIN   courses c          ON c.course_id   = cs.course_id
JOIN   schedules sc       ON sc.section_id = cs.section_id
LEFT JOIN lecturers l     ON l.lecturer_id = cs.lecturer_id
LEFT JOIN user_accounts u ON u.user_id     = l.user_id
WHERE  cs.semester_id = '20261'
  AND  cs.status = 'OPEN'
ORDER  BY sc.day_of_week, sc.start_period, cs.section_id;

-- Câu 8 | Loại: CB (INSERT) | Yêu cầu: Thêm một học phần mới thử nghiệm ('IT9991' - Cloud Foundations, 3 tín chỉ, tỷ trọng 0.40/0.60) vào bảng courses.
INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight)
VALUES ('IT9991', 'Cloud Foundations', 1, 3, 0.40, 0.60);

-- Câu 9 | Loại: CB (UPDATE) | Yêu cầu: Cập nhật số tín chỉ của học phần 'IT9991' từ 3 lên 4 tín chỉ và đổi tỷ trọng điểm thành 0.30/0.70.
UPDATE courses
SET    credits = 4, midterm_weight = 0.30, final_weight = 0.70
WHERE  course_id = 'IT9991';

-- Câu 10 | Loại: CB (DELETE) | Yêu cầu: Xóa học phần thử nghiệm 'IT9991' vừa tạo khỏi bảng courses để giữ nguyên dữ liệu chuẩn.
DELETE FROM courses
WHERE  course_id = 'IT9991';

-- =====================================================================
--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
-- =====================================================================

-- Câu 11 | Loại: NC - Truy vấn lồng (Subquery) [Nhóm A] | Yêu cầu: Tìm các phòng học có sức chứa lớn hơn sức chứa trung bình của tất cả các phòng trong hệ thống.
SELECT room_id, building, capacity
FROM   rooms
WHERE  capacity > (SELECT AVG(capacity) FROM rooms)
ORDER  BY capacity DESC, room_id;

-- Câu 12 | Loại: NC - CTE (WITH) [Nhóm A] | Yêu cầu: Dùng CTE tính số sinh viên đang đăng ký trên mỗi lớp học phần kỳ 20261 và lọc ra các lớp còn chỗ trống kèm tỷ lệ lấp đầy (%).
WITH section_fill AS (
    SELECT cs.section_id, cs.section_code, cs.course_id, cs.max_capacity,
           COUNT(r.registration_id) FILTER (WHERE r.status = 'REGISTERED') AS enrolled
    FROM   class_sections cs
    LEFT JOIN registrations r ON r.section_id = cs.section_id
    WHERE  cs.semester_id = '20261' AND cs.status = 'OPEN'
    GROUP  BY cs.section_id, cs.section_code, cs.course_id, cs.max_capacity
)
SELECT section_id, section_code, course_id, enrolled, max_capacity,
       (max_capacity - enrolled) AS cho_trong,
       ROUND(enrolled * 100.0 / max_capacity, 1) AS ty_le_lap_day
FROM   section_fill
WHERE  enrolled < max_capacity
ORDER  BY ty_le_lap_day DESC, section_id;

-- Câu 13 | Loại: NC - View [Nhóm A] | Yêu cầu: Tạo view vw_son_curriculum_summary tổng hợp số môn học và tổng số tín chỉ bắt buộc/tự chọn theo từng chương trình đào tạo, rồi truy vấn kiểm tra view.
CREATE OR REPLACE VIEW vw_son_curriculum_summary AS
SELECT p.program_code, p.program_name,
       COUNT(cu.course_id) AS so_mon,
       COALESCE(SUM(CASE WHEN cu.is_mandatory THEN c.credits ELSE 0 END), 0) AS tin_chi_bat_buoc,
       COALESCE(SUM(CASE WHEN NOT cu.is_mandatory THEN c.credits ELSE 0 END), 0) AS tin_chi_tu_chon
FROM   programs p
LEFT JOIN curricula cu ON cu.program_id = p.program_id
LEFT JOIN courses c    ON c.course_id   = cu.course_id
GROUP  BY p.program_code, p.program_name;

SELECT * FROM vw_son_curriculum_summary ORDER BY program_code;

-- Câu 14 | Loại: NC - Index [Nhóm A] | Yêu cầu: Tạo composite index idx_son_schedules_day_period trên bảng schedules(day_of_week, start_period, end_period), kiểm tra trong pg_indexes và phân tích bằng EXPLAIN ANALYZE.
CREATE INDEX IF NOT EXISTS idx_son_schedules_day_period
    ON schedules (day_of_week, start_period, end_period);

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'schedules' AND indexname = 'idx_son_schedules_day_period';

EXPLAIN ANALYZE
SELECT section_id, day_of_week, start_period, end_period
FROM   schedules
WHERE  day_of_week = 1 AND start_period BETWEEN 1 AND 3;

-- Câu 15 | Loại: NC - Function [Nhóm B] | Yêu cầu: Viết hàm fn_son_count_open_sections_by_course(p_course_id, p_semester_id) trả về số lớp đang OPEN của học phần trong học kỳ chỉ định và gọi kiểm tra.
CREATE OR REPLACE FUNCTION fn_son_count_open_sections_by_course(
    p_course_id   VARCHAR,
    p_semester_id VARCHAR
)
RETURNS INT AS $$
DECLARE
    v_count INT;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM   class_sections
    WHERE  course_id   = p_course_id
      AND  semester_id = p_semester_id
      AND  status      = 'OPEN';
    RETURN v_count;
END;
$$ LANGUAGE plpgsql;

SELECT fn_son_count_open_sections_by_course('IT3292', '20261') AS so_lop_it3292_mo;

-- Câu 16 | Loại: NC - Procedure [Nhóm B] | Yêu cầu: Viết stored procedure sp_son_update_section_capacity(p_section_id, p_new_max_cap) cập nhật chỉ tiêu lớp (có kiểm tra sức chứa phòng), gọi bằng CALL và kiểm tra kết quả.
CREATE OR REPLACE PROCEDURE sp_son_update_section_capacity(
    p_section_id  INT,
    p_new_max_cap INT
)
LANGUAGE plpgsql AS $$
BEGIN
    IF p_new_max_cap <= 0 THEN
        RAISE EXCEPTION 'max_capacity must be positive';
    END IF;
    UPDATE class_sections
    SET    max_capacity = p_new_max_cap
    WHERE  section_id = p_section_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Section % not found', p_section_id;
    END IF;
END;
$$;

CALL sp_son_update_section_capacity(102, 45);
SELECT section_id, section_code, max_capacity FROM class_sections WHERE section_id = 102;
CALL sp_son_update_section_capacity(102, 40);

-- Câu 17 | Loại: NC - Trigger [Nhóm B] | Yêu cầu: Tạo trigger trg_son_check_prereq_exists trên bảng course_prerequisites ngăn chặn chèn chu trình tiên quyết trực tiếp hai chiều (A yêu cầu B khi B đã yêu cầu A) và chạy khối lệnh minh chứng trigger kích hoạt.
CREATE OR REPLACE FUNCTION fn_son_no_reverse_prereq()
RETURNS TRIGGER AS $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM course_prerequisites
        WHERE  course_id = NEW.prereq_course_id
          AND  prereq_course_id = NEW.course_id
    ) THEN
        RAISE EXCEPTION 'Direct prerequisite cycle detected between % and %', NEW.course_id, NEW.prereq_course_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_son_check_prereq_cycle ON course_prerequisites;
CREATE TRIGGER trg_son_check_prereq_cycle
BEFORE INSERT OR UPDATE ON course_prerequisites
FOR EACH ROW EXECUTE FUNCTION fn_son_no_reverse_prereq();

DO $$
BEGIN
    INSERT INTO course_prerequisites (course_id, prereq_course_id)
    VALUES ('IT1110', 'IT3230');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Trigger fired as expected: %', SQLERRM;
END $$;

-- Câu 18 | Loại: NC - Transaction [Nhóm B] | Yêu cầu: Thực hiện giao dịch thêm phòng học mới và hủy bằng ROLLBACK, đồng thời minh họa kiểm tra điều kiện trong khối DO dùng RAISE EXCEPTION khi sức chứa không hợp lệ.
BEGIN;
INSERT INTO rooms (room_id, building, capacity) VALUES ('C7-999', 'C7', 35);
SELECT room_id, capacity FROM rooms WHERE room_id = 'C7-999';
ROLLBACK;

DO $$
DECLARE
    v_cap INT := 5;
BEGIN
    IF v_cap < 15 THEN
        RAISE EXCEPTION 'Transaction aborted: room capacity (%) below minimum 15', v_cap;
    END IF;
    INSERT INTO rooms (room_id, building, capacity) VALUES ('C7-999', 'C7', v_cap);
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT room_id FROM rooms WHERE room_id = 'C7-999';

-- Câu 19 | Loại: NC - Role/Permission [Nhóm B] | Yêu cầu: Tạo role role_son_scheduler, cấp quyền SELECT trên courses, rooms và INSERT/UPDATE trên schedules, sau đó thu hồi INSERT và kiểm tra lại trong information_schema.role_table_grants.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_son_scheduler') THEN
        CREATE ROLE role_son_scheduler;
    END IF;
END $$;

GRANT SELECT ON courses, rooms TO role_son_scheduler;
GRANT SELECT, INSERT, UPDATE ON schedules TO role_son_scheduler;
REVOKE INSERT ON schedules FROM role_son_scheduler;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_son_scheduler'
ORDER  BY table_name, privilege_type;

-- Câu 20 | Loại: NC - Backup/Restore [Nhóm B] | Yêu cầu: Sao lưu bảng danh mục không khóa ngoại 'rooms' từ CSDL academic_mgmt ra file rooms_backup.sql, khôi phục vào CSDL rỗng 'kiemtra' và đối chiếu COUNT(*).
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t rooms -f rooms_backup.sql
--   psql -U postgres -d kiemtra -f rooms_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS rooms_restored FROM rooms;"
SELECT COUNT(*) AS rooms_source_count FROM rooms;
