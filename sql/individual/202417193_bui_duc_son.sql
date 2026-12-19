-- Cau 1 | CB (SELECT) | Liet ke hoc phan tu 3 tin chi tro len
SELECT c.course_id, c.course_name, c.credits, c.midterm_weight, c.final_weight, f.faculty_name
FROM   courses c
JOIN   faculties f ON f.faculty_id = c.faculty_id
WHERE  c.credits >= 3
ORDER  BY c.credits DESC, c.course_id ASC;

-- Cau 2 | CB (SELECT) | Hien thi khung CTDT nganh ICT (IT-E7)
SELECT cu.recommended_term, c.course_id, c.course_name, c.credits, cu.is_mandatory
FROM   curricula cu
JOIN   programs p ON p.program_id = cu.program_id
JOIN   courses c  ON c.course_id  = cu.course_id
WHERE  p.program_code = 'IT-E7'
ORDER  BY cu.recommended_term, c.course_id;

-- Cau 3 | CB (SELECT) | Liet ke hoc phan co dieu kien tien quyet
SELECT cp.course_id, c1.course_name AS mon_hoc, cp.prereq_course_id, c2.course_name AS mon_tien_quyet
FROM   course_prerequisites cp
JOIN   courses c1 ON c1.course_id = cp.course_id
JOIN   courses c2 ON c2.course_id = cp.prereq_course_id
ORDER  BY cp.course_id, cp.prereq_course_id;

-- Cau 4 | CB (SELECT) | Thong ke phong hoc va suc chua theo toa nha
SELECT building, COUNT(*) AS so_phong, SUM(capacity) AS tong_suc_chua, MAX(capacity) AS suc_chua_lon_nhat
FROM   rooms
GROUP  BY building
ORDER  BY tong_suc_chua DESC;

-- Cau 5 | CB (SELECT) | Thong ke lop hoc phan theo ky va trang thai
SELECT cs.semester_id, cs.status, COUNT(*) AS so_lop, SUM(cs.max_capacity) AS tong_chi_tieu
FROM   class_sections cs
GROUP  BY cs.semester_id, cs.status
ORDER  BY cs.semester_id DESC, cs.status;

-- Cau 6 | CB (SELECT) | Phong hoc duoc dung cho tu 3 lop tro len
SELECT r.room_id, r.building, r.capacity, COUNT(cs.section_id) AS so_lop_su_dung
FROM   rooms r
JOIN   class_sections cs ON cs.room_id = r.room_id
GROUP  BY r.room_id, r.building, r.capacity
HAVING COUNT(cs.section_id) >= 3
ORDER  BY so_lop_su_dung DESC, r.room_id;

-- Cau 7 | CB (SELECT) | Thoi khoa bieu cac lop OPEN ky 20261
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

-- Cau 8 | CB (INSERT) | Them hoc phan thu nghiem IT9991
INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight)
VALUES ('IT9991', 'Cloud Foundations', 1, 3, 0.40, 0.60);

-- Cau 9 | CB (UPDATE) | Cap nhat tin chi va ty trong hoc phan IT9991
UPDATE courses
SET    credits = 4, midterm_weight = 0.30, final_weight = 0.70
WHERE  course_id = 'IT9991';

-- Cau 10 | CB (DELETE) | Xoa hoc phan thu nghiem IT9991
DELETE FROM courses
WHERE  course_id = 'IT9991';

-- Cau 11 | NC (Subquery) | Tim phong hoc lon hon suc chua TB
SELECT room_id, building, capacity
FROM   rooms
WHERE  capacity > (SELECT AVG(capacity) FROM rooms)
ORDER  BY capacity DESC, room_id;

-- Cau 12 | NC (CTE) | Cac lop ky 20261 con cho trong va ty le lap day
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

-- Cau 13 | NC (View) | Tao view tong hop so mon va tin chi theo CTDT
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

-- Cau 14 | NC (Index) | Tao composite index tren schedules
CREATE INDEX IF NOT EXISTS idx_son_schedules_day_period
    ON schedules (day_of_week, start_period, end_period);

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'schedules' AND indexname = 'idx_son_schedules_day_period';

EXPLAIN ANALYZE
SELECT section_id, day_of_week, start_period, end_period
FROM   schedules
WHERE  day_of_week = 1 AND start_period BETWEEN 1 AND 3;

-- Cau 15 | NC (Function) | Ham dem so lop OPEN cua hoc phan theo ky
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

-- Cau 16 | NC (Procedure) | Cap nhat suc chua toi da cua lop hoc phan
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

-- Cau 17 | NC (Trigger) | Chan chu trinh tien quyet hai chieu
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

-- Cau 18 | NC (Transaction) | Test ROLLBACK va RAISE EXCEPTION khi them phong hoc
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

-- Cau 19 | NC (Role) | Tao role_son_scheduler va phan quyen xep lich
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

-- Cau 20 | NC (Backup/Restore) | Backup va restore bang rooms sang CSDL kiemtra
-- Chay tren PowerShell:
--   pg_dump -U postgres -d academic_mgmt -t rooms -f rooms_backup.sql
--   psql -U postgres -d kiemtra -f rooms_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS rooms_restored FROM rooms;"
SELECT COUNT(*) AS rooms_source_count FROM rooms;
