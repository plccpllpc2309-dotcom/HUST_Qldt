-- Cau 1 | CB (SELECT) | Liet ke SV K69 nganh ICT (IT-E7)
SELECT s.student_id, u.full_name, s.dob, s.gender, s.academic_status, p.program_code
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
WHERE  s.cohort = 'K69'
  AND  p.program_code = 'IT-E7'
ORDER  BY s.student_id;

-- Cau 2 | CB (SELECT) | Dem so SV theo chuong trinh dao tao va khoa
SELECT p.program_code, p.program_name, s.cohort, COUNT(*) AS so_sinh_vien
FROM   students s
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY p.program_code, p.program_name, s.cohort
ORDER  BY p.program_code, s.cohort;

-- Cau 3 | CB (SELECT) | Liet ke dang ky hieu luc ky 20261
SELECT r.registration_id, r.student_id, u.full_name, cs.section_code, cs.course_id, r.registered_at
FROM   registrations r
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
JOIN   class_sections cs ON cs.section_id = r.section_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
ORDER  BY r.registration_id
LIMIT  30;

-- Cau 4 | CB (SELECT) | Diem TB va so diem A/A+ theo hoc phan ky 20241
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

-- Cau 5 | CB (SELECT) | Giang vien day tu 2 lop tro len
SELECT l.lecturer_id, u.full_name, l.title, f.faculty_code, COUNT(cs.section_id) AS so_lop_day
FROM   lecturers l
JOIN   user_accounts u   ON u.user_id    = l.user_id
JOIN   faculties f       ON f.faculty_id = l.faculty_id
JOIN   class_sections cs ON cs.lecturer_id = l.lecturer_id
GROUP  BY l.lecturer_id, u.full_name, l.title, f.faculty_code
HAVING COUNT(cs.section_id) >= 2
ORDER  BY so_lop_day DESC, l.lecturer_id;

-- Cau 6 | CB (SELECT) | Top 10 SV diem cao nhat mon IT3292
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

-- Cau 7 | CB (SELECT) | Tong tin chi dang ky ky 20261 (>= 3 TC)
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

-- Cau 8 | CB (INSERT) | Them dang ky thu nghiem SV 202417102 lop 106
INSERT INTO registrations (student_id, section_id, status)
VALUES ('202417102', 106, 'REGISTERED');

-- Cau 9 | CB (UPDATE) | Doi trang thai dang ky thu nghiem sang DROPPED
UPDATE registrations
SET    status = 'DROPPED'
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'REGISTERED';

-- Cau 10 | CB (DELETE) | Xoa dang ky thu nghiem da DROPPED
DELETE FROM registrations
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'DROPPED';

-- Cau 11 | NC (Subquery) | Tim SV chua dang ky lop nao ky 20261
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

-- Cau 12 | NC (CTE) | Top 15 SV co GPA ky 20241 >= 3.20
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

-- Cau 13 | NC (View) | Tao view so tin chi no (diem F) cua tung SV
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

-- Cau 14 | NC (Index) | Tao partial index tren grades(letter_grade) da khoa
CREATE INDEX IF NOT EXISTS idx_bao_grades_locked_letter
    ON grades (letter_grade)
    WHERE status = 'LOCKED';

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'grades' AND indexname = 'idx_bao_grades_locked_letter';

EXPLAIN ANALYZE
SELECT COUNT(*) FROM grades WHERE status = 'LOCKED' AND letter_grade = 'F';

-- Cau 15 | NC (Function) | Ham lay CPA tich luy theo MSSV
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

-- Cau 16 | NC (Procedure) | Cap nhat gioi han tin chi SV (12..28)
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

-- Cau 17 | NC (Trigger) | Chan SV bi DISMISSED dang ky lop moi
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

-- Cau 18 | NC (Transaction) | Test ROLLBACK va RAISE EXCEPTION khi diem ngoai [0, 10]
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

-- Cau 19 | NC (Role) | Tao role_bao_grader va phan quyen nhap diem
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_bao_grader') THEN
        CREATE ROLE role_bao_grader;
    END IF;
END $$;

GRANT SELECT ON vw_student_transcript, grades TO role_bao_grader;
GRANT UPDATE (midterm_score, final_score, status) ON grades TO role_bao_grader;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_bao_grader'
ORDER  BY table_name, privilege_type;

-- Cau 20 | NC (Backup/Restore) | Backup va restore bang faculties sang CSDL kiemtra
-- Chay tren PowerShell:
--   pg_dump -U postgres -d academic_mgmt -t faculties -f faculties_backup.sql
--   psql -U postgres -d kiemtra -f faculties_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS faculties_restored FROM faculties;"
SELECT COUNT(*) AS faculties_source_count FROM faculties;
