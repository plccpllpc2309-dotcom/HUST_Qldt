-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  05 — Roles & Least-Privilege Security (HUST Week 9 & Week 10 Patterns)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--
--  Tạo:
--    app_user      (password: app123)  — tài khoản ứng dụng Java (quyền tối thiểu)
--    academic_lan  (password: acad123) — member of academic_role
--    finance_minh  (password: fin123)  — member of finance_role
--    readonly_report_role              — group role chỉ đọc (+ default privileges)
-- =====================================================================
SET client_min_messages = warning;

-- =====================================================================
--  PART 1 — VERIFY SCHEMA & CREATE ROLES
-- =====================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables
                   WHERE table_schema = 'public' AND table_name = 'class_sections') THEN
        RAISE EXCEPTION 'Thiếu bảng nền. Hãy chạy 01_schema.sql, 02_views_triggers.sql, 03_indexes.sql, 04_seed_data.sql trước.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_user') THEN
        CREATE ROLE app_user;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'readonly_report_role') THEN
        CREATE ROLE readonly_report_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'academic_role') THEN
        CREATE ROLE academic_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'finance_role') THEN
        CREATE ROLE finance_role;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'academic_lan') THEN
        CREATE ROLE academic_lan LOGIN PASSWORD 'acad123';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'finance_minh') THEN
        CREATE ROLE finance_minh LOGIN PASSWORD 'fin123';
    END IF;
END $$;

ALTER ROLE app_user LOGIN PASSWORD 'app123';

-- Bỏ app_user khỏi mọi role nhóm (tránh quyền kế thừa ngoài ý muốn)
DO $$
DECLARE r text;
BEGIN
    FOR r IN SELECT g.rolname
             FROM   pg_auth_members m
             JOIN   pg_roles g ON g.oid = m.roleid
             WHERE  m.member = 'app_user'::regrole
    LOOP
        EXECUTE format('REVOKE %I FROM app_user', r);
    END LOOP;
END $$;

-- =====================================================================
--  PART 2 — LEAST-PRIVILEGE GRANTS FOR app_user
-- =====================================================================

REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM app_user;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_user;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM app_user;

DO $$ BEGIN
    EXECUTE format('GRANT CONNECT ON DATABASE %I TO app_user, academic_lan, finance_minh', current_database());
END $$;

GRANT USAGE ON SCHEMA public TO app_user, readonly_report_role, academic_role, finance_role;

GRANT SELECT ON roles, faculties, programs, rooms, lecturers TO app_user;
GRANT SELECT, INSERT, UPDATE ON curricula, user_accounts, students, courses, course_prerequisites,
                                semesters, class_sections, schedules, registrations, grades, tuitions TO app_user;
GRANT SELECT, INSERT ON payments, audit_logs TO app_user;
GRANT DELETE ON course_prerequisites, schedules TO app_user;

GRANT SELECT ON vw_open_sections, vw_student_timetable, vw_student_transcript,
                vw_student_gpa, vw_student_cpa, vw_tuition_debt, vw_grade_distribution TO app_user;

GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO app_user;
GRANT EXECUTE ON FUNCTION fn_recalculate_tuition(VARCHAR, VARCHAR) TO app_user;
GRANT EXECUTE ON FUNCTION fn_evaluate_academic_warnings(VARCHAR)   TO app_user;

-- =====================================================================
--  PART 3 — WEEK 9 RBAC GROUP ROLES & DEFAULT PRIVILEGES
-- =====================================================================

GRANT SELECT ON ALL TABLES IN SCHEMA public TO readonly_report_role;
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
    GRANT SELECT ON TABLES TO readonly_report_role;

GRANT SELECT ON ALL TABLES IN SCHEMA public TO academic_role;
GRANT INSERT, UPDATE ON courses, course_prerequisites, curricula, semesters, class_sections, schedules TO academic_role;
GRANT UPDATE (status, locked_by, locked_at, updated_at) ON grades TO academic_role;
GRANT UPDATE (academic_status, max_credits_allowed) ON students TO academic_role;
GRANT INSERT ON audit_logs TO academic_role;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO academic_role;
GRANT EXECUTE ON FUNCTION fn_recalculate_tuition(VARCHAR, VARCHAR) TO academic_role;
GRANT EXECUTE ON FUNCTION fn_evaluate_academic_warnings(VARCHAR)   TO academic_role;

GRANT SELECT ON students, user_accounts, semesters, tuitions, payments, vw_tuition_debt TO finance_role;
GRANT UPDATE (tuition_per_credit) ON semesters TO finance_role;
GRANT INSERT, UPDATE ON tuitions TO finance_role;
GRANT INSERT ON payments, audit_logs TO finance_role;
GRANT USAGE ON SEQUENCE tuitions_tuition_id_seq, payments_payment_id_seq, audit_logs_log_id_seq TO finance_role;
GRANT EXECUTE ON FUNCTION fn_recalculate_tuition(VARCHAR, VARCHAR) TO finance_role;

GRANT academic_role TO academic_lan;
GRANT finance_role  TO finance_minh;

-- =====================================================================
--  QUICK CHECK — Roles & Table ACLs
-- =====================================================================

SELECT rolname, rolcanlogin
FROM   pg_roles
WHERE  rolname IN ('app_user', 'readonly_report_role', 'academic_role', 'finance_role', 'academic_lan', 'finance_minh')
ORDER  BY rolname;

SELECT relname AS table_name, relacl AS privileges
FROM   pg_class
WHERE  relnamespace = 'public'::regnamespace
  AND  relkind IN ('r', 'v')
  AND  relname IN ('class_sections', 'registrations', 'grades', 'tuitions', 'payments', 'audit_logs', 'user_accounts')
ORDER  BY relname;
