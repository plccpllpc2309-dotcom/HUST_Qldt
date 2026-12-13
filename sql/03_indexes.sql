-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  03 — Indexes (HUST Week 8: Partial Unique, Composite, Partial, FK, Pattern Ops)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
-- =====================================================================
SET client_min_messages = warning;

-- =====================================================================
--  PART 1 — PARTIAL UNIQUE INDEX (BR-01: No Duplicate Active Course/Semester)
-- =====================================================================
CREATE UNIQUE INDEX IF NOT EXISTS uq_reg_student_course_sem_active
    ON registrations (student_id, course_id, semester_id)
    WHERE status = 'REGISTERED';

-- =====================================================================
--  PART 2 — COMPOSITE & PARTIAL INDEXES (Leftmost Prefix & Hot Queries)
-- =====================================================================
CREATE INDEX IF NOT EXISTS idx_sections_sem_status
    ON class_sections (semester_id, status, section_id);

CREATE INDEX IF NOT EXISTS idx_sections_open_course
    ON class_sections (course_id, semester_id)
    WHERE status = 'OPEN';

CREATE INDEX IF NOT EXISTS idx_reg_section_active
    ON registrations (section_id)
    WHERE status = 'REGISTERED';

CREATE INDEX IF NOT EXISTS idx_reg_student_sem
    ON registrations (student_id, semester_id, status);

CREATE INDEX IF NOT EXISTS idx_tuitions_sem_status
    ON tuitions (semester_id, status);

CREATE INDEX IF NOT EXISTS idx_audit_table_time
    ON audit_logs (table_name, created_at DESC);

-- =====================================================================
--  PART 3 — FOREIGN-KEY & PATTERN-MATCHING INDEXES
--  (PostgreSQL does NOT auto-index FK columns)
-- =====================================================================
CREATE INDEX IF NOT EXISTS idx_sections_lecturer
    ON class_sections (lecturer_id, semester_id);

CREATE INDEX IF NOT EXISTS idx_sections_room
    ON class_sections (room_id, semester_id);

CREATE INDEX IF NOT EXISTS idx_schedules_section
    ON schedules (section_id, day_of_week, start_period);

CREATE INDEX IF NOT EXISTS idx_payments_tuition
    ON payments (tuition_id, paid_at DESC);

CREATE INDEX IF NOT EXISTS idx_courses_name_pattern
    ON courses (course_name text_pattern_ops);

-- =====================================================================
--  QUICK CHECK — List All Indexes
-- =====================================================================
SELECT tablename, indexname, indexdef
FROM   pg_indexes
WHERE  schemaname = 'public'
ORDER  BY tablename, indexname;
