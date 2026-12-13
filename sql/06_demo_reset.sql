-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  06 — Reset Demo Scenarios (matches w9_trans_setup.sql / w10_app_setup_dbeaver.sql)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--
--  Chạy lại script này trước mỗi lần demo (khi không terminal nào đang đăng ký dở)
--  để đưa các tình huống demo về đúng trạng thái ban đầu:
--    Section 101 (IT3292) : OPEN, max_capacity=3, 2 SV -> Race Condition (sv_bao vs sv_cong)
--    Section 105 (IT2030) : OPEN, min_capacity=5, 1 SV (SUBMITTED) -> Lock / Cancel demo
--    Student 202410001    : Nợ học phí kỳ 20251 (3,000,000 VND) -> BR-15 demo
--    Student 202410002    : ACTIVE (24 tc), nợ 10 tc kỳ 20251 -> BR-12 warning demo
-- =====================================================================
SET client_min_messages = warning;

BEGIN;

SET LOCAL app.allow_locked_grade_edit = 'true';

-- Kiểm tra dữ liệu nền
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM class_sections WHERE section_id IN (101, 102, 103, 104, 105, 106)) <> 6 THEN
        RAISE EXCEPTION 'Thiếu class_sections 101-106. Hãy chạy 04_seed_data.sql trước.';
    END IF;
    IF (SELECT COUNT(*) FROM students WHERE student_id IN ('202417193', '202417101', '202417102', '202410001', '202410002')) <> 5 THEN
        RAISE EXCEPTION 'Thiếu 5 sinh viên mẫu. Hãy chạy 04_seed_data.sql trước.';
    END IF;
END $$;

-- Đưa học kỳ 20261 về cửa sổ đăng ký đang mở và học phí chuẩn
UPDATE semesters
SET    reg_start          = CURRENT_TIMESTAMP - INTERVAL '30 days',
       reg_end            = CURRENT_TIMESTAMP + INTERVAL '180 days',
       tuition_per_credit = 800000,
       is_current         = TRUE
WHERE  semester_id = '20261';

-- Đưa các lớp kỳ 20261 về trạng thái OPEN chuẩn
UPDATE class_sections SET status = 'OPEN', max_capacity = 3,  min_capacity = 2 WHERE section_id = 101;
UPDATE class_sections SET status = 'OPEN', max_capacity = 40, min_capacity = 0 WHERE section_id = 102;
UPDATE class_sections SET status = 'OPEN', max_capacity = 30, min_capacity = 0 WHERE section_id = 103;
UPDATE class_sections SET status = 'OPEN', max_capacity = 30, min_capacity = 0 WHERE section_id = 104;
UPDATE class_sections SET status = 'OPEN', max_capacity = 35, min_capacity = 5 WHERE section_id = 105;
UPDATE class_sections SET status = 'OPEN', max_capacity = 40, min_capacity = 0 WHERE section_id = 106;

-- Xóa đăng ký, điểm, học phí, thanh toán kỳ 20261 và khôi phục 3 dòng đăng ký gốc
DELETE FROM payments
WHERE  tuition_id IN (SELECT tuition_id FROM tuitions WHERE semester_id = '20261');

DELETE FROM tuitions WHERE semester_id = '20261';

DELETE FROM grades
WHERE  registration_id IN (SELECT registration_id FROM registrations WHERE semester_id = '20261');

DELETE FROM registrations WHERE semester_id = '20261';

INSERT INTO registrations (student_id, section_id, course_id, semester_id, status) VALUES
    ('202410001', 101, 'IT3292', '20261', 'REGISTERED'),
    ('202417193', 101, 'IT3292', '20261', 'REGISTERED'),
    ('202417193', 105, 'IT2030', '20261', 'REGISTERED');

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status)
SELECT r.registration_id, 8.0, NULL, 0.40, 0.60, 'DRAFT'
FROM   registrations r
WHERE  r.semester_id = '20261' AND r.student_id = '202410001' AND r.section_id = 101;

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status)
SELECT r.registration_id, 7.5, NULL, 0.40, 0.60, 'DRAFT'
FROM   registrations r
WHERE  r.semester_id = '20261' AND r.student_id = '202417193' AND r.section_id = 101;

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status)
SELECT r.registration_id, 8.5, 9.0, 0.40, 0.60, 'SUBMITTED'
FROM   registrations r
WHERE  r.semester_id = '20261' AND r.student_id = '202417193' AND r.section_id = 105;

SELECT fn_recalculate_tuition('202410001', '20261');
SELECT fn_recalculate_tuition('202417193', '20261');

-- Khôi phục nợ học phí kỳ 20251 cho sv_an (202410001)
DELETE FROM payments
WHERE  tuition_id IN (
    SELECT tuition_id FROM tuitions
    WHERE  student_id = '202410001' AND semester_id = '20251'
);

SELECT fn_recalculate_tuition('202410001', '20251');

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, 1500000, 'CASH', 4, 'Partial payment 20251'
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';

UPDATE tuitions
SET    paid_amount = 1500000,
       status      = 'PARTIAL'
WHERE  student_id  = '202410001'
  AND  semester_id = '20251';

-- Khôi phục trạng thái học vụ trước khi chạy đánh giá cảnh cáo (BR-12)
UPDATE students
SET    academic_status     = 'ACTIVE',
       max_credits_allowed = 24
WHERE  student_id IN ('202417193', '202417101', '202417102', '202410001', '202410002');

-- Khôi phục trạng thái LOCKED cho điểm kỳ 20251 (phòng trường hợp đã unlock trước đó)
UPDATE grades g
SET    status    = 'LOCKED',
       locked_by = COALESCE(locked_by, 2),
       locked_at = COALESCE(locked_at, TIMESTAMP '2026-01-20 10:00:00')
FROM   registrations r
WHERE  g.registration_id = r.registration_id
  AND  r.semester_id     = '20251';

-- Xác nhận trạng thái trước khi COMMIT
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM registrations WHERE section_id = 101 AND status = 'REGISTERED') <> 2 THEN
        RAISE EXCEPTION 'Section 101 cần đúng 2 sinh viên đang đăng ký (2/3 suất)';
    END IF;
    IF (SELECT COUNT(*) FROM registrations WHERE section_id = 105 AND status = 'REGISTERED') <> 1 THEN
        RAISE EXCEPTION 'Section 105 cần đúng 1 sinh viên đang đăng ký (1/5 min_capacity)';
    END IF;
    IF (SELECT (total_amount - paid_amount) FROM tuitions WHERE student_id = '202410001' AND semester_id = '20251') <> 3000000 THEN
        RAISE EXCEPTION 'Sinh viên 202410001 cần còn nợ đúng 3,000,000 VND kỳ 20251';
    END IF;
END $$;

COMMIT;

ANALYZE class_sections;
ANALYZE registrations;
ANALYZE grades;
ANALYZE tuitions;
ANALYZE payments;

-- =====================================================================
--  QUICK CHECK — Verify Demo States Ready
-- =====================================================================

SELECT section_id, section_code, course_id, max_capacity, min_capacity,
       enrolled_count, remaining_slots, status
FROM   vw_open_sections
WHERE  semester_id = '20261'
ORDER  BY section_id;

SELECT student_id, student_name, semester_id, total_amount, paid_amount, remaining_debt, status
FROM   vw_tuition_debt
WHERE  student_id = '202410001'
ORDER  BY semester_id;
