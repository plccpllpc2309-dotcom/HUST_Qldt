-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  07 — Reset Roles & RLS Policies (matches w9_trans_reset.sql)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--  Chỉ chạy khi muốn xóa toàn bộ role và policy RLS để chạy lại 05_roles_security.sql.
-- =====================================================================
SET client_min_messages = warning;

DROP POLICY IF EXISTS pol_users_student_select    ON user_accounts;
DROP POLICY IF EXISTS pol_users_staff_select      ON user_accounts;
DROP POLICY IF EXISTS pol_users_admin_all         ON user_accounts;
DROP POLICY IF EXISTS pol_students_student_select ON students;
DROP POLICY IF EXISTS pol_students_staff_select   ON students;
DROP POLICY IF EXISTS pol_students_academic_all   ON students;
DROP POLICY IF EXISTS pol_reg_student_select      ON registrations;
DROP POLICY IF EXISTS pol_reg_student_insert      ON registrations;
DROP POLICY IF EXISTS pol_reg_student_update      ON registrations;
DROP POLICY IF EXISTS pol_reg_staff_select        ON registrations;
DROP POLICY IF EXISTS pol_reg_academic_all        ON registrations;
DROP POLICY IF EXISTS pol_grades_student_select   ON grades;
DROP POLICY IF EXISTS pol_grades_student_insert   ON grades;
DROP POLICY IF EXISTS pol_grades_lecturer_select  ON grades;
DROP POLICY IF EXISTS pol_grades_lecturer_update  ON grades;
DROP POLICY IF EXISTS pol_grades_staff_select     ON grades;
DROP POLICY IF EXISTS pol_grades_academic_all     ON grades;
DROP POLICY IF EXISTS pol_tuitions_student_select ON tuitions;
DROP POLICY IF EXISTS pol_tuitions_report_select  ON tuitions;
DROP POLICY IF EXISTS pol_tuitions_finance_all    ON tuitions;
DROP POLICY IF EXISTS pol_payments_student_select ON payments;
DROP POLICY IF EXISTS pol_payments_report_select  ON payments;
DROP POLICY IF EXISTS pol_payments_finance_all    ON payments;

ALTER TABLE IF EXISTS user_accounts DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS students      DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS registrations DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS grades        DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS tuitions      DISABLE ROW LEVEL SECURITY;
ALTER TABLE IF EXISTS payments      DISABLE ROW LEVEL SECURITY;

DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'app_user',
        'db_student',
        'db_lecturer',
        'db_academic',
        'db_faculty',
        'db_finance',
        'db_admin',
        'academic_lan',
        'finance_minh',
        'readonly_report_role',
        'academic_role',
        'finance_role'
    ]
    LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('REASSIGN OWNED BY %I TO postgres', r);
            EXECUTE format('DROP OWNED BY %I', r);
        END IF;
    END LOOP;
END $$;

DROP ROLE IF EXISTS
    app_user, db_student, db_lecturer, db_academic, db_faculty, db_finance, db_admin,
    academic_lan, finance_minh, readonly_report_role, academic_role, finance_role;

SELECT CASE WHEN COUNT(*) = 0 THEN 'All project roles dropped cleanly'
            ELSE 'Remaining roles: ' || string_agg(rolname, ', ') END AS result
FROM   pg_roles
WHERE  rolname IN (
    'app_user', 'db_student', 'db_lecturer', 'db_academic', 'db_faculty',
    'db_finance', 'db_admin', 'academic_lan', 'finance_minh',
    'readonly_report_role', 'academic_role', 'finance_role'
);
