-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  05 — Roles, Least-Privilege Gateway, Column ACLs & Row-Level Security
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
-- =====================================================================
SET client_min_messages = warning;

DO $$
DECLARE
    r_name TEXT;
    g_name TEXT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.tables
                   WHERE table_schema = 'public' AND table_name = 'class_sections') THEN
        RAISE EXCEPTION 'Thiếu bảng nền. Hãy chạy 01_schema.sql, 02_views_triggers.sql, 03_indexes.sql, 04_seed_data.sql trước.';
    END IF;

    FOREACH r_name IN ARRAY ARRAY[
        'app_user', 'db_student', 'db_lecturer', 'db_academic',
        'db_faculty', 'db_finance', 'db_admin',
        'academic_lan', 'finance_minh',
        'readonly_report_role', 'academic_role', 'finance_role'
    ]
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r_name) THEN
            EXECUTE format('CREATE ROLE %I', r_name);
        END IF;
    END LOOP;

    FOREACH r_name IN ARRAY ARRAY[
        'app_user', 'db_student', 'db_lecturer', 'db_academic',
        'db_faculty', 'db_finance', 'db_admin',
        'academic_lan', 'finance_minh',
        'readonly_report_role', 'academic_role', 'finance_role'
    ]
    LOOP
        FOR g_name IN
            SELECT g.rolname
            FROM   pg_auth_members m
            JOIN   pg_roles g ON g.oid = m.roleid
            WHERE  m.member = r_name::regrole
        LOOP
            EXECUTE format('REVOKE %I FROM %I', g_name, r_name);
        END LOOP;
    END LOOP;
END $$;

ALTER ROLE app_user     LOGIN PASSWORD 'app123';
ALTER ROLE db_student   LOGIN PASSWORD 'stu123';
ALTER ROLE db_lecturer  LOGIN PASSWORD 'lec123';
ALTER ROLE db_academic  LOGIN PASSWORD 'acad123';
ALTER ROLE db_faculty   LOGIN PASSWORD 'fac123';
ALTER ROLE db_finance   LOGIN PASSWORD 'fin123';
ALTER ROLE db_admin     LOGIN PASSWORD 'adm123';
ALTER ROLE academic_lan LOGIN PASSWORD 'acad123';
ALTER ROLE finance_minh LOGIN PASSWORD 'fin123';

DO $$
DECLARE
    r_name TEXT;
BEGIN
    FOREACH r_name IN ARRAY ARRAY[
        'app_user', 'db_student', 'db_lecturer', 'db_academic',
        'db_faculty', 'db_finance', 'db_admin',
        'academic_lan', 'finance_minh',
        'readonly_report_role', 'academic_role', 'finance_role'
    ]
    LOOP
        EXECUTE format('REVOKE ALL ON SCHEMA public FROM %I', r_name);
        EXECUTE format('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM %I', r_name);
        EXECUTE format('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM %I', r_name);
        EXECUTE format('REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM %I', r_name);
        EXECUTE format('REVOKE ALL ON ALL PROCEDURES IN SCHEMA public FROM %I', r_name);
    END LOOP;
END $$;

REVOKE ALL ON FUNCTION
    fn_authenticate_user(VARCHAR, VARCHAR),
    fn_section_enrolled_count(INT),
    fn_demo_scale_summary(),
    fn_demo_top_cpa(INT),
    fn_demo_grade_distribution(VARCHAR),
    fn_demo_tuition_overview(VARCHAR),
    fn_recalculate_tuition(VARCHAR, VARCHAR),
    fn_evaluate_academic_warnings(VARCHAR)
FROM PUBLIC;

REVOKE ALL ON PROCEDURE
    sp_cancel_under_enrolled_sections(VARCHAR),
    sp_lock_section_grades(INT, INT),
    sp_record_tuition_payment(INT, BIGINT, VARCHAR, INT, TEXT)
FROM PUBLIC;

DO $$
BEGIN
    EXECUTE format(
        'GRANT CONNECT ON DATABASE %I TO app_user, db_student, db_lecturer, db_academic, db_faculty, db_finance, db_admin, academic_lan, finance_minh',
        current_database()
    );
END $$;

GRANT USAGE ON SCHEMA public TO
    app_user, db_student, db_lecturer, db_academic, db_faculty, db_finance, db_admin,
    readonly_report_role, academic_role, finance_role;

-- 1) Pre-login gateway account: public catalog + SECURITY DEFINER auth/showcase only
GRANT SELECT ON
    faculties, programs, courses, curricula, course_prerequisites, semesters, rooms, vw_open_sections
TO app_user;

GRANT EXECUTE ON FUNCTION
    fn_authenticate_user(VARCHAR, VARCHAR),
    fn_demo_scale_summary(),
    fn_demo_top_cpa(INT),
    fn_demo_grade_distribution(VARCHAR),
    fn_demo_tuition_overview(VARCHAR)
TO app_user;

-- 2) Per-role account: STUDENT (db_student) — scoped by RLS to own student_id
GRANT SELECT ON
    faculties, programs, courses, curricula, course_prerequisites,
    semesters, rooms, lecturers, class_sections, schedules,
    students, tuitions, payments
TO db_student;

GRANT SELECT (user_id, full_name, email) ON user_accounts TO db_student;
GRANT UPDATE (updated_at) ON class_sections TO db_student;
GRANT SELECT, INSERT (student_id, section_id, status), UPDATE (status, updated_at) ON registrations TO db_student;
GRANT SELECT, INSERT (registration_id, midterm_weight, final_weight, status) ON grades TO db_student;

GRANT SELECT ON
    vw_open_sections, vw_student_timetable, vw_student_transcript,
    vw_student_gpa, vw_student_cpa, vw_tuition_debt
TO db_student;

GRANT USAGE, SELECT ON SEQUENCE registrations_registration_id_seq, grades_grade_id_seq TO db_student;
GRANT EXECUTE ON FUNCTION fn_section_enrolled_count(INT), fn_recalculate_tuition(VARCHAR, VARCHAR) TO db_student;

-- 3) Per-role account: LECTURER (db_lecturer) — scoped by RLS on assigned section grades
GRANT SELECT ON
    faculties, programs, courses, semesters, rooms, lecturers,
    students, class_sections, schedules, registrations, grades,
    vw_open_sections, vw_student_transcript
TO db_lecturer;

GRANT SELECT (user_id, full_name, email) ON user_accounts TO db_lecturer;
GRANT UPDATE (midterm_score, final_score, status, updated_at) ON grades TO db_lecturer;

-- 4) Group role & login: ACADEMIC_AFFAIRS (academic_role -> db_academic, academic_lan)
GRANT SELECT ON
    roles, faculties, programs, courses, curricula, course_prerequisites,
    semesters, rooms, lecturers, students, class_sections, schedules,
    registrations, grades,
    vw_open_sections, vw_student_timetable, vw_student_transcript,
    vw_student_gpa, vw_student_cpa, vw_grade_distribution
TO academic_role;

GRANT SELECT (user_id, full_name, email) ON user_accounts TO academic_role;
GRANT INSERT, UPDATE ON courses, course_prerequisites, curricula, semesters, class_sections, schedules TO academic_role;
GRANT DELETE ON course_prerequisites, schedules TO academic_role;
GRANT UPDATE (status, updated_at) ON registrations TO academic_role;
GRANT UPDATE (status, locked_by, locked_at, updated_at) ON grades TO academic_role;
GRANT UPDATE (academic_status, max_credits_allowed) ON students TO academic_role;
GRANT USAGE, SELECT ON SEQUENCE class_sections_section_id_seq, schedules_schedule_id_seq TO academic_role;

GRANT EXECUTE ON FUNCTION
    fn_recalculate_tuition(VARCHAR, VARCHAR),
    fn_evaluate_academic_warnings(VARCHAR),
    fn_section_enrolled_count(INT)
TO academic_role;

GRANT EXECUTE ON PROCEDURE
    sp_cancel_under_enrolled_sections(VARCHAR),
    sp_lock_section_grades(INT, INT)
TO academic_role;

GRANT academic_role TO db_academic, academic_lan;

-- 5) Per-role account: FACULTY_STAFF (db_faculty) — no semester/grade-lock/warning writes
GRANT SELECT ON
    faculties, programs, courses, curricula, course_prerequisites,
    semesters, rooms, lecturers, students, class_sections, schedules,
    registrations, grades, vw_open_sections, vw_grade_distribution
TO db_faculty;

GRANT SELECT (user_id, full_name, email) ON user_accounts TO db_faculty;
GRANT INSERT, UPDATE ON courses, course_prerequisites, curricula, class_sections, schedules TO db_faculty;
GRANT DELETE ON course_prerequisites, schedules TO db_faculty;
GRANT USAGE, SELECT ON SEQUENCE class_sections_section_id_seq, schedules_schedule_id_seq TO db_faculty;

-- 6) Group role & login: FINANCE (finance_role -> db_finance, finance_minh)
GRANT SELECT ON
    faculties, programs, semesters, students, courses, class_sections,
    registrations, tuitions, payments, vw_tuition_debt
TO finance_role;

GRANT SELECT (user_id, full_name, email) ON user_accounts TO finance_role;
GRANT UPDATE (tuition_per_credit) ON semesters TO finance_role;
GRANT INSERT, UPDATE ON tuitions TO finance_role;
GRANT INSERT ON payments TO finance_role;
GRANT USAGE, SELECT ON SEQUENCE tuitions_tuition_id_seq, payments_payment_id_seq TO finance_role;
GRANT EXECUTE ON FUNCTION fn_recalculate_tuition(VARCHAR, VARCHAR) TO finance_role;
GRANT EXECUTE ON PROCEDURE sp_record_tuition_payment(INT, BIGINT, VARCHAR, INT, TEXT) TO finance_role;

GRANT finance_role TO db_finance, finance_minh;

-- 7) Per-role account: ADMIN (db_admin) — account & audit management without password_hash exposure
GRANT SELECT ON roles, audit_logs TO db_admin;
GRANT SELECT (user_id, username, full_name, email, role_id, is_active, created_at) ON user_accounts TO db_admin;
GRANT INSERT (username, password_hash, full_name, email, role_id, is_active) ON user_accounts TO db_admin;
GRANT UPDATE (is_active, role_id) ON user_accounts TO db_admin;
GRANT USAGE, SELECT ON SEQUENCE user_accounts_user_id_seq TO db_admin;

-- 8) Read-only reporting role (audit_logs & domain tables, password_hash excluded)
GRANT SELECT ON
    roles, faculties, programs, students, lecturers, courses, curricula, course_prerequisites,
    semesters, rooms, class_sections, schedules, registrations, grades, tuitions, payments, audit_logs,
    vw_open_sections, vw_student_timetable, vw_student_transcript,
    vw_student_gpa, vw_student_cpa, vw_tuition_debt, vw_grade_distribution
TO readonly_report_role;

GRANT SELECT (user_id, username, full_name, email, role_id, is_active, created_at) ON user_accounts TO readonly_report_role;

-- =====================================================================
--  ROW-LEVEL SECURITY (RLS) POLICIES
-- =====================================================================

ALTER TABLE user_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE students      ENABLE ROW LEVEL SECURITY;
ALTER TABLE registrations ENABLE ROW LEVEL SECURITY;
ALTER TABLE grades        ENABLE ROW LEVEL SECURITY;
ALTER TABLE tuitions      ENABLE ROW LEVEL SECURITY;
ALTER TABLE payments      ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS pol_users_student_select ON user_accounts;
DROP POLICY IF EXISTS pol_users_staff_select   ON user_accounts;
DROP POLICY IF EXISTS pol_users_admin_all      ON user_accounts;

CREATE POLICY pol_users_student_select ON user_accounts
    FOR SELECT TO db_student
    USING (
        user_id = NULLIF(current_setting('app.current_user_id', true), '')::INT
        OR EXISTS (SELECT 1 FROM public.lecturers l WHERE l.user_id = user_accounts.user_id)
    );

CREATE POLICY pol_users_staff_select ON user_accounts
    FOR SELECT TO db_lecturer, academic_role, db_faculty, finance_role, readonly_report_role
    USING (true);

CREATE POLICY pol_users_admin_all ON user_accounts
    FOR ALL TO db_admin
    USING (true)
    WITH CHECK (true);

DROP POLICY IF EXISTS pol_students_student_select ON students;
DROP POLICY IF EXISTS pol_students_staff_select   ON students;
DROP POLICY IF EXISTS pol_students_academic_all   ON students;

CREATE POLICY pol_students_student_select ON students
    FOR SELECT TO db_student
    USING (student_id = current_setting('app.current_student_id', true));

CREATE POLICY pol_students_staff_select ON students
    FOR SELECT TO db_lecturer, db_faculty, finance_role, readonly_report_role
    USING (true);

CREATE POLICY pol_students_academic_all ON students
    FOR ALL TO academic_role
    USING (true)
    WITH CHECK (true);

DROP POLICY IF EXISTS pol_reg_student_select ON registrations;
DROP POLICY IF EXISTS pol_reg_student_insert ON registrations;
DROP POLICY IF EXISTS pol_reg_student_update ON registrations;
DROP POLICY IF EXISTS pol_reg_staff_select   ON registrations;
DROP POLICY IF EXISTS pol_reg_academic_all   ON registrations;

CREATE POLICY pol_reg_student_select ON registrations
    FOR SELECT TO db_student
    USING (student_id = current_setting('app.current_student_id', true));

CREATE POLICY pol_reg_student_insert ON registrations
    FOR INSERT TO db_student
    WITH CHECK (student_id = current_setting('app.current_student_id', true));

CREATE POLICY pol_reg_student_update ON registrations
    FOR UPDATE TO db_student
    USING (student_id = current_setting('app.current_student_id', true))
    WITH CHECK (student_id = current_setting('app.current_student_id', true));

CREATE POLICY pol_reg_staff_select ON registrations
    FOR SELECT TO db_lecturer, db_faculty, finance_role, readonly_report_role
    USING (true);

CREATE POLICY pol_reg_academic_all ON registrations
    FOR ALL TO academic_role
    USING (true)
    WITH CHECK (true);

DROP POLICY IF EXISTS pol_grades_student_select  ON grades;
DROP POLICY IF EXISTS pol_grades_student_insert  ON grades;
DROP POLICY IF EXISTS pol_grades_lecturer_select ON grades;
DROP POLICY IF EXISTS pol_grades_lecturer_update ON grades;
DROP POLICY IF EXISTS pol_grades_staff_select    ON grades;
DROP POLICY IF EXISTS pol_grades_academic_all    ON grades;

CREATE POLICY pol_grades_student_select ON grades
    FOR SELECT TO db_student
    USING (
        EXISTS (
            SELECT 1 FROM public.registrations r
            WHERE  r.registration_id = grades.registration_id
              AND  r.student_id = current_setting('app.current_student_id', true)
        )
    );

CREATE POLICY pol_grades_student_insert ON grades
    FOR INSERT TO db_student
    WITH CHECK (
        status = 'DRAFT'
        AND midterm_score IS NULL
        AND final_score IS NULL
        AND EXISTS (
            SELECT 1 FROM public.registrations r
            WHERE  r.registration_id = grades.registration_id
              AND  r.student_id = current_setting('app.current_student_id', true)
        )
    );

CREATE POLICY pol_grades_lecturer_select ON grades
    FOR SELECT TO db_lecturer
    USING (
        EXISTS (
            SELECT 1
            FROM   public.registrations r
            JOIN   public.class_sections cs ON cs.section_id = r.section_id
            WHERE  r.registration_id = grades.registration_id
              AND  cs.lecturer_id = current_setting('app.current_lecturer_id', true)
        )
    );

CREATE POLICY pol_grades_lecturer_update ON grades
    FOR UPDATE TO db_lecturer
    USING (
        EXISTS (
            SELECT 1
            FROM   public.registrations r
            JOIN   public.class_sections cs ON cs.section_id = r.section_id
            WHERE  r.registration_id = grades.registration_id
              AND  cs.lecturer_id = current_setting('app.current_lecturer_id', true)
        )
    )
    WITH CHECK (
        status IN ('DRAFT', 'SUBMITTED')
        AND EXISTS (
            SELECT 1
            FROM   public.registrations r
            JOIN   public.class_sections cs ON cs.section_id = r.section_id
            WHERE  r.registration_id = grades.registration_id
              AND  cs.lecturer_id = current_setting('app.current_lecturer_id', true)
        )
    );

CREATE POLICY pol_grades_staff_select ON grades
    FOR SELECT TO db_faculty, readonly_report_role
    USING (true);

CREATE POLICY pol_grades_academic_all ON grades
    FOR ALL TO academic_role
    USING (true)
    WITH CHECK (true);

DROP POLICY IF EXISTS pol_tuitions_student_select ON tuitions;
DROP POLICY IF EXISTS pol_tuitions_report_select  ON tuitions;
DROP POLICY IF EXISTS pol_tuitions_finance_all    ON tuitions;

CREATE POLICY pol_tuitions_student_select ON tuitions
    FOR SELECT TO db_student
    USING (student_id = current_setting('app.current_student_id', true));

CREATE POLICY pol_tuitions_report_select ON tuitions
    FOR SELECT TO readonly_report_role
    USING (true);

CREATE POLICY pol_tuitions_finance_all ON tuitions
    FOR ALL TO finance_role
    USING (true)
    WITH CHECK (true);

DROP POLICY IF EXISTS pol_payments_student_select ON payments;
DROP POLICY IF EXISTS pol_payments_report_select  ON payments;
DROP POLICY IF EXISTS pol_payments_finance_all    ON payments;

CREATE POLICY pol_payments_student_select ON payments
    FOR SELECT TO db_student
    USING (
        EXISTS (
            SELECT 1 FROM public.tuitions t
            WHERE  t.tuition_id = payments.tuition_id
              AND  t.student_id = current_setting('app.current_student_id', true)
        )
    );

CREATE POLICY pol_payments_report_select ON payments
    FOR SELECT TO readonly_report_role
    USING (true);

CREATE POLICY pol_payments_finance_all ON payments
    FOR ALL TO finance_role
    USING (true)
    WITH CHECK (true);

-- =====================================================================
--  QUICK CHECK — Roles, Table ACLs & RLS Policies
-- =====================================================================

SELECT rolname, rolcanlogin
FROM   pg_roles
WHERE  rolname IN (
    'app_user', 'db_student', 'db_lecturer', 'db_academic', 'db_faculty',
    'db_finance', 'db_admin', 'academic_lan', 'finance_minh',
    'readonly_report_role', 'academic_role', 'finance_role'
)
ORDER  BY rolname;

SELECT relname AS table_name, relrowsecurity AS rls_enabled, relacl AS privileges
FROM   pg_class
WHERE  relnamespace = 'public'::regnamespace
  AND  relkind IN ('r', 'v')
  AND  relname IN ('students', 'registrations', 'grades', 'tuitions', 'payments', 'audit_logs', 'user_accounts', 'vw_open_sections')
ORDER  BY relname;

SELECT tablename, policyname, cmd, roles
FROM   pg_policies
WHERE  schemaname = 'public'
ORDER  BY tablename, policyname;
