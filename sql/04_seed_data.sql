-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  04 — Sample Seed Data (Small Clean Dataset)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--
--  Dataset overview:
--    12 users (password: 123456) | 3 faculties | 3 programs (IT-E7, IT-1, IT-2)
--    3 lecturers | 5 students (sv_son, sv_bao, sv_cong in IT-E7; sv_an in IT-1; sv_binh in IT-2)
--    8 courses | 3 semesters (20251, 20252, 20261) | 9 class sections | 15 registrations
--
--  Demo scenarios ready after running:
--    Section 101 (152001, IT3292): OPEN, max_capacity=3, 2 enrolled -> Race condition (sv_bao vs sv_cong)
--    Section 102 (152002, IT3292): OPEN -> Duplicate course test for sv_son (BR-01)
--    Section 103 (152003, IT3290): OPEN, Mon P2-P4 -> Timetable overlap test with 101 Mon P1-P3 (BR-03)
--    Section 104 (152004, IT3160): OPEN, prereq IT3230 -> Prereq test (sv_bao fails, sv_son passes) (BR-02)
--    Section 105 (152005, IT2030): OPEN, min_capacity=5, 1 enrolled (SUBMITTED grade) -> Lock / Cancel demo (BR-08)
--    Student 202410001 (sv_an):    Unpaid 20251 tuition debt (3,000,000 VND) -> Tuition restriction demo (BR-15)
--    Student 202410002 (sv_binh):  10 failed credits in 20251 -> Academic warning evaluation demo (BR-12)
-- =====================================================================
SET client_min_messages = warning;

TRUNCATE TABLE
    audit_logs,
    payments,
    tuitions,
    grades,
    registrations,
    schedules,
    class_sections,
    rooms,
    semesters,
    course_prerequisites,
    curricula,
    courses,
    lecturers,
    students,
    programs,
    faculties,
    user_accounts,
    roles
RESTART IDENTITY CASCADE;

-- =====================================================================
--  PART 1 — ROLES & USER ACCOUNTS (All demo passwords: '123456')
-- =====================================================================

INSERT INTO roles (role_id, role_name, description) VALUES
    (1, 'STUDENT',          'Enrolls in courses, views timetable, grades, and tuition'),
    (2, 'LECTURER',         'Views teaching schedule, rosters, enters and submits grades'),
    (3, 'ACADEMIC_AFFAIRS', 'Manages semesters, classes, schedules, grade locks, and warnings'),
    (4, 'FACULTY_STAFF',    'Maintains curricula, proposes/opens sections, assigns lecturers'),
    (5, 'FINANCE',          'Configures tuition rates, records payments, tracks tuition debt'),
    (6, 'ADMIN',            'Manages accounts, roles, permissions, and inspects audit logs');

INSERT INTO user_accounts (user_id, username, password_hash, full_name, email, role_id, is_active) VALUES
    (1,  'admin',    encode(sha256('123456'::bytea), 'hex'), 'System Administrator',  'admin@hust.edu.vn',              6, TRUE),
    (2,  'academic', encode(sha256('123456'::bytea), 'hex'), 'Nguyen Thi Lan',        'academic@hust.edu.vn',           3, TRUE),
    (3,  'faculty',  encode(sha256('123456'::bytea), 'hex'), 'Tran Minh Duc',         'faculty@soict.hust.edu.vn',      4, TRUE),
    (4,  'finance',  encode(sha256('123456'::bytea), 'hex'), 'Le Quang Minh',         'finance@hust.edu.vn',            5, TRUE),
    (5,  'gv001',    encode(sha256('123456'::bytea), 'hex'), 'Do Ba Lam',             'lamdb@soict.hust.edu.vn',        2, TRUE),
    (6,  'gv002',    encode(sha256('123456'::bytea), 'hex'), 'Nguyen Thi Thu Trang',  'trangntt@soict.hust.edu.vn',     2, TRUE),
    (7,  'gv003',    encode(sha256('123456'::bytea), 'hex'), 'Tran Van Hung',         'hungtv@fami.hust.edu.vn',        2, TRUE),
    (8,  'sv_son',   encode(sha256('123456'::bytea), 'hex'), 'Bui Duc Son',           'son.bd2417193@sis.hust.edu.vn',  1, TRUE),
    (9,  'sv_bao',   encode(sha256('123456'::bytea), 'hex'), 'Pham Duc Gia Bao',      'bao.pdg2417101@sis.hust.edu.vn', 1, TRUE),
    (10, 'sv_cong',  encode(sha256('123456'::bytea), 'hex'), 'Pham Le Cong',          'cong.pl2417102@sis.hust.edu.vn', 1, TRUE),
    (11, 'sv_an',    encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van An',         'an.nv2410001@sis.hust.edu.vn',   1, TRUE),
    (12, 'sv_binh',  encode(sha256('123456'::bytea), 'hex'), 'Tran Thi Binh',         'binh.tt2410002@sis.hust.edu.vn', 1, TRUE);

-- =====================================================================
--  PART 2 — FACULTIES, PROGRAMS, LECTURERS, STUDENTS
-- =====================================================================

INSERT INTO faculties (faculty_id, faculty_code, faculty_name) VALUES
    (1, 'SOICT', 'School of Information and Communication Technology'),
    (2, 'FAMI',  'Faculty of Mathematics and Informatics'),
    (3, 'SEEE',  'School of Electrical and Electronic Engineering');

INSERT INTO programs (program_id, program_code, program_name, faculty_id, total_credits_required) VALUES
    (1, 'IT-E7', 'Global ICT',           1, 132),
    (2, 'IT-1',  'Computer Science',     1, 132),
    (3, 'IT-2',  'Computer Engineering', 1, 132);

INSERT INTO lecturers (lecturer_id, user_id, faculty_id, title) VALUES
    ('GV001', 5, 1, 'Assoc. Prof.'),
    ('GV002', 6, 1, 'Dr.'),
    ('GV003', 7, 2, 'MSc.');

INSERT INTO students (student_id, user_id, program_id, cohort, dob, gender, academic_status, max_credits_allowed) VALUES
    ('202417193', 8,  1, 'K69', DATE '2006-02-14', 'M', 'ACTIVE', 24),   -- sv_son  (IT-E7 Global ICT)
    ('202417101', 9,  1, 'K69', DATE '2006-05-20', 'M', 'ACTIVE', 24),   -- sv_bao  (IT-E7 Global ICT)
    ('202417102', 10, 1, 'K69', DATE '2006-08-11', 'M', 'ACTIVE', 24),   -- sv_cong (IT-E7 Global ICT)
    ('202410001', 11, 2, 'K69', DATE '2006-05-10', 'M', 'ACTIVE', 24),   -- sv_an   (IT-1 Computer Science)
    ('202410002', 12, 3, 'K69', DATE '2006-08-22', 'F', 'ACTIVE', 24);   -- sv_binh (IT-2 Computer Engineering)

-- =====================================================================
--  PART 3 — COURSES, CURRICULA, PREREQUISITES
-- =====================================================================

INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight) VALUES
    ('IT1110', 'Introduction to IT',                 1, 3, 0.40, 0.60),
    ('MI1114', 'Calculus I',                         2, 3, 0.30, 0.70),
    ('IT3230', 'C Programming',                      1, 4, 0.40, 0.60),
    ('IT3292', 'Database Systems',                   1, 3, 0.40, 0.60),
    ('IT3290', 'Database Lab',                       1, 2, 0.40, 0.60),
    ('IT3160', 'Introduction to AI',                 1, 3, 0.30, 0.70),
    ('IT3283', 'Computer Architecture',              1, 4, 0.40, 0.60),
    ('IT2030', 'Technical Writing and Presentation', 1, 3, 0.40, 0.60);

INSERT INTO curricula (program_id, course_id, recommended_term, is_mandatory) VALUES
    (1, 'IT1110', 1, TRUE),
    (1, 'MI1114', 1, TRUE),
    (1, 'IT3230', 2, TRUE),
    (1, 'IT2030', 2, TRUE),
    (1, 'IT3292', 3, TRUE),
    (1, 'IT3290', 3, TRUE),
    (1, 'IT3283', 3, TRUE),
    (1, 'IT3160', 4, FALSE),
    (2, 'IT1110', 1, TRUE),
    (2, 'MI1114', 1, TRUE),
    (2, 'IT3230', 2, TRUE),
    (2, 'IT3292', 3, TRUE),
    (2, 'IT3290', 3, TRUE),
    (2, 'IT3160', 4, TRUE),
    (3, 'IT1110', 1, TRUE),
    (3, 'MI1114', 1, TRUE),
    (3, 'IT3230', 2, TRUE),
    (3, 'IT3283', 3, TRUE),
    (3, 'IT3292', 3, TRUE),
    (3, 'IT3290', 3, FALSE);

INSERT INTO course_prerequisites (course_id, prereq_course_id) VALUES
    ('IT3230', 'IT1110'),
    ('IT3292', 'IT1110'),
    ('IT3290', 'IT1110'),
    ('IT3283', 'IT1110'),
    ('IT3160', 'IT3230');

-- =====================================================================
--  PART 4 — SEMESTERS, ROOMS, CLASS SECTIONS, SCHEDULES
-- =====================================================================

INSERT INTO semesters (semester_id, semester_name, start_date, end_date, reg_start, reg_end, tuition_per_credit, is_current) VALUES
    ('20251', 'Semester 2025.1', DATE '2025-09-01', DATE '2026-01-15',
     TIMESTAMP '2025-08-01 08:00:00', TIMESTAMP '2025-09-10 23:59:59', 750000, FALSE),
    ('20252', 'Semester 2025.2', DATE '2026-02-01', DATE '2026-06-30',
     TIMESTAMP '2026-01-05 08:00:00', TIMESTAMP '2026-01-25 23:59:59', 750000, FALSE),
    ('20261', 'Semester 2026.1', CURRENT_DATE - INTERVAL '10 days', CURRENT_DATE + INTERVAL '140 days',
     CURRENT_TIMESTAMP - INTERVAL '30 days', CURRENT_TIMESTAMP + INTERVAL '180 days', 800000, TRUE);

INSERT INTO rooms (room_id, building, capacity) VALUES
    ('B1-301', 'B1', 60),
    ('B1-302', 'B1', 50),
    ('D9-401', 'D9', 45),
    ('TC-205', 'TC', 40),
    ('C7-102', 'C7', 25);

INSERT INTO class_sections (section_id, section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status) VALUES
    (1,   '151001', 'IT1110', '20251', 'GV001', 'B1-301', 50, 5, 'CLOSED'),
    (2,   '151002', 'MI1114', '20251', 'GV003', 'TC-205', 40, 5, 'CLOSED'),
    (3,   '151003', 'IT3230', '20251', 'GV002', 'D9-401', 45, 5, 'CLOSED'),
    (101, '152001', 'IT3292', '20261', 'GV001', 'B1-301', 3,  2, 'OPEN'),   -- Race-condition demo: max 3, 2 enrolled
    (102, '152002', 'IT3292', '20261', 'GV002', 'B1-302', 40, 0, 'OPEN'),
    (103, '152003', 'IT3290', '20261', 'GV002', 'D9-401', 30, 0, 'OPEN'),   -- Overlaps Mon P2-P4 with section 101
    (104, '152004', 'IT3160', '20261', 'GV002', 'D9-401', 30, 0, 'OPEN'),   -- Requires IT3230
    (105, '152005', 'IT2030', '20261', 'GV003', 'TC-205', 35, 5, 'OPEN'),   -- Under-enrolled demo: 1/5 enrolled
    (106, '152006', 'IT3283', '20261', 'GV001', 'B1-301', 40, 0, 'OPEN');

INSERT INTO schedules (section_id, day_of_week, start_period, end_period) VALUES
    (1,   1, 1, 3),
    (2,   2, 1, 3),
    (3,   3, 1, 4),
    (101, 1, 1, 3),
    (102, 3, 1, 3),
    (103, 1, 2, 4),
    (104, 2, 1, 3),
    (105, 4, 4, 6),
    (106, 5, 1, 4);

-- =====================================================================
--  PART 5 — REGISTRATIONS, GRADES, TUITIONS, PAYMENTS
-- =====================================================================

INSERT INTO registrations (registration_id, student_id, section_id, course_id, semester_id, status) VALUES
    (1,  '202417193', 1,   'IT1110', '20251', 'REGISTERED'),
    (2,  '202417193', 2,   'MI1114', '20251', 'REGISTERED'),
    (3,  '202417193', 3,   'IT3230', '20251', 'REGISTERED'),
    (4,  '202417101', 1,   'IT1110', '20251', 'REGISTERED'),
    (5,  '202417101', 2,   'MI1114', '20251', 'REGISTERED'),
    (6,  '202417102', 1,   'IT1110', '20251', 'REGISTERED'),
    (7,  '202417102', 2,   'MI1114', '20251', 'REGISTERED'),
    (8,  '202410001', 1,   'IT1110', '20251', 'REGISTERED'),
    (9,  '202410001', 2,   'MI1114', '20251', 'REGISTERED'),
    (10, '202410002', 1,   'IT1110', '20251', 'REGISTERED'),
    (11, '202410002', 2,   'MI1114', '20251', 'REGISTERED'),
    (12, '202410002', 3,   'IT3230', '20251', 'REGISTERED'),
    (13, '202410001', 101, 'IT3292', '20261', 'REGISTERED'),
    (14, '202417193', 101, 'IT3292', '20261', 'REGISTERED'),
    (15, '202417193', 105, 'IT2030', '20261', 'REGISTERED');

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status, locked_by, locked_at) VALUES
    (1,  8.5, 9.0,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (2,  8.0, 8.5,  0.30, 0.70, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (3,  9.0, 9.5,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (4,  8.0, 8.0,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (5,  7.5, 7.0,  0.30, 0.70, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (6,  7.0, 8.5,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (7,  8.5, 8.0,  0.30, 0.70, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (8,  6.5, 7.0,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (9,  6.0, 6.5,  0.30, 0.70, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (10, 3.0, 3.5,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (11, 2.5, 3.0,  0.30, 0.70, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (12, 3.5, 2.5,  0.40, 0.60, 'LOCKED',    2, TIMESTAMP '2026-01-20 10:00:00'),
    (13, 8.0, NULL, 0.40, 0.60, 'DRAFT',     NULL, NULL),
    (14, 7.5, NULL, 0.40, 0.60, 'DRAFT',     NULL, NULL),
    (15, 8.5, 9.0,  0.40, 0.60, 'SUBMITTED', NULL, NULL);

SELECT fn_recalculate_tuition('202417193', '20251');
SELECT fn_recalculate_tuition('202417101', '20251');
SELECT fn_recalculate_tuition('202417102', '20251');
SELECT fn_recalculate_tuition('202410001', '20251');
SELECT fn_recalculate_tuition('202410002', '20251');
SELECT fn_recalculate_tuition('202410001', '20261');
SELECT fn_recalculate_tuition('202417193', '20261');

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, total_amount, 'BANK_TRANSFER', 4, 'Full tuition 20251'
FROM   tuitions
WHERE  semester_id = '20251'
  AND  student_id IN ('202417193', '202417101', '202417102', '202410002');

UPDATE tuitions
SET    paid_amount = total_amount,
       status      = 'PAID'
WHERE  semester_id = '20251'
  AND  student_id IN ('202417193', '202417101', '202417102', '202410002');

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, 1500000, 'CASH', 4, 'Partial payment 20251'
FROM   tuitions
WHERE  semester_id = '20251'
  AND  student_id  = '202410001';

UPDATE tuitions
SET    paid_amount = 1500000,
       status      = 'PARTIAL'
WHERE  semester_id = '20251'
  AND  student_id  = '202410001';

-- =====================================================================
--  PART 6 — SYNC SEQUENCES & ANALYZE PLANNER STATS
-- =====================================================================

SELECT setval(pg_get_serial_sequence('roles',          'role_id'),         (SELECT COALESCE(MAX(role_id), 1)         FROM roles));
SELECT setval(pg_get_serial_sequence('user_accounts',  'user_id'),         (SELECT COALESCE(MAX(user_id), 1)         FROM user_accounts));
SELECT setval(pg_get_serial_sequence('faculties',      'faculty_id'),      (SELECT COALESCE(MAX(faculty_id), 1)      FROM faculties));
SELECT setval(pg_get_serial_sequence('programs',       'program_id'),      (SELECT COALESCE(MAX(program_id), 1)      FROM programs));
SELECT setval(pg_get_serial_sequence('class_sections', 'section_id'),      (SELECT COALESCE(MAX(section_id), 1)      FROM class_sections));
SELECT setval(pg_get_serial_sequence('schedules',      'schedule_id'),     (SELECT COALESCE(MAX(schedule_id), 1)     FROM schedules));
SELECT setval(pg_get_serial_sequence('registrations',  'registration_id'), (SELECT COALESCE(MAX(registration_id), 1) FROM registrations));
SELECT setval(pg_get_serial_sequence('grades',         'grade_id'),        (SELECT COALESCE(MAX(grade_id), 1)        FROM grades));
SELECT setval(pg_get_serial_sequence('tuitions',       'tuition_id'),      (SELECT COALESCE(MAX(tuition_id), 1)      FROM tuitions));
SELECT setval(pg_get_serial_sequence('payments',       'payment_id'),      (SELECT COALESCE(MAX(payment_id), 1)      FROM payments));
SELECT setval(pg_get_serial_sequence('audit_logs',     'log_id'),          (SELECT COALESCE(MAX(log_id), 1)          FROM audit_logs));

ANALYZE;

-- =====================================================================
--  PART 7 — QUICK CHECK
-- =====================================================================

SELECT 'roles' AS table_name, COUNT(*) AS row_count FROM roles
UNION ALL SELECT 'user_accounts',        COUNT(*) FROM user_accounts
UNION ALL SELECT 'programs',             COUNT(*) FROM programs
UNION ALL SELECT 'students',             COUNT(*) FROM students
UNION ALL SELECT 'lecturers',            COUNT(*) FROM lecturers
UNION ALL SELECT 'courses',              COUNT(*) FROM courses
UNION ALL SELECT 'class_sections',       COUNT(*) FROM class_sections
UNION ALL SELECT 'registrations',        COUNT(*) FROM registrations
UNION ALL SELECT 'grades',               COUNT(*) FROM grades
UNION ALL SELECT 'tuitions',             COUNT(*) FROM tuitions
UNION ALL SELECT 'payments',             COUNT(*) FROM payments
UNION ALL SELECT 'audit_logs',           COUNT(*) FROM audit_logs;

SELECT s.student_id, u.username, u.full_name, p.program_code, p.program_name, s.cohort
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
ORDER  BY s.student_id;

SELECT section_id, section_code, course_id, max_capacity, min_capacity, enrolled_count, remaining_slots, schedule_text
FROM   vw_open_sections
WHERE  semester_id = '20261'
ORDER  BY section_id;
