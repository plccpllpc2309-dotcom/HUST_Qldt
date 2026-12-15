-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  04 — Sample & Bulk Seed Data (>= 1,637 rows in main tables)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--
--  Dataset summary:
--    18 tables | 204 user_accounts | 180 students (15 named + 165 bulk)
--    20 lecturers (7 named + 13 bulk) | 24 HUST courses | 5 semesters
--    109 class_sections | 1,637 registrations | 1,637 grades
--    ~880 tuitions | ~730 payments
--
--  Named demo accounts (password for all: 123456):
--    Students (15): sv_son (202417193), sv_bao (202417101), sv_cong (202417102),
--                   sv_an (202410001), sv_binh (202410002), sv_chi..sv_oanh (202410003..202410012)
--    Lecturers (7): gv001..gv007 (GV001..GV007)
--    Staff     (4): academic, faculty, finance, admin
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

SELECT setseed(0.42);

-- =====================================================================
--  PART 1 — ROLES & NAMED USER ACCOUNTS (4 Staff, 7 Lecturers, 15 Students)
-- =====================================================================

INSERT INTO roles (role_id, role_name, description) VALUES
    (1, 'STUDENT',          'Enrolls in courses, views timetable, grades, and tuition'),
    (2, 'LECTURER',         'Views teaching schedule, rosters, enters and submits grades'),
    (3, 'ACADEMIC_AFFAIRS', 'Manages semesters, classes, schedules, grade locks, and warnings'),
    (4, 'FACULTY_STAFF',    'Maintains curricula, proposes/opens sections, assigns lecturers'),
    (5, 'FINANCE',          'Configures tuition rates, records payments, tracks tuition debt'),
    (6, 'ADMIN',            'Manages accounts, roles, permissions, and inspects audit logs');

INSERT INTO user_accounts (user_id, username, password_hash, full_name, email, role_id, is_active) VALUES
    (1,  'admin',    encode(sha256('123456'::bytea), 'hex'), 'System Administrator', 'admin@hust.edu.vn',              6, TRUE),
    (2,  'academic', encode(sha256('123456'::bytea), 'hex'), 'Nguyen Thi Lan',       'academic@hust.edu.vn',           3, TRUE),
    (3,  'faculty',  encode(sha256('123456'::bytea), 'hex'), 'Tran Minh Duc',        'faculty@soict.hust.edu.vn',      4, TRUE),
    (4,  'finance',  encode(sha256('123456'::bytea), 'hex'), 'Le Quang Minh',        'finance@hust.edu.vn',            5, TRUE),
    (5,  'gv001',    encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van Cuong',     'cuongnv@soict.hust.edu.vn',      2, TRUE),
    (6,  'gv002',    encode(sha256('123456'::bytea), 'hex'), 'Tran Thi Dung',        'dungtt@soict.hust.edu.vn',       2, TRUE),
    (7,  'gv003',    encode(sha256('123456'::bytea), 'hex'), 'Le Van Em',            'emlv@fami.hust.edu.vn',          2, TRUE),
    (8,  'gv004',    encode(sha256('123456'::bytea), 'hex'), 'Pham Thi Hoa',         'hoapt@soict.hust.edu.vn',        2, TRUE),
    (9,  'gv005',    encode(sha256('123456'::bytea), 'hex'), 'Hoang Van Khoa',       'khoahv@seee.hust.edu.vn',        2, TRUE),
    (10, 'gv006',    encode(sha256('123456'::bytea), 'hex'), 'Vu Thi Lan',           'lanvt@fami.hust.edu.vn',         2, TRUE),
    (11, 'gv007',    encode(sha256('123456'::bytea), 'hex'), 'Dang Van Minh',        'minhdv@soict.hust.edu.vn',       2, TRUE),
    (12, 'sv_son',   encode(sha256('123456'::bytea), 'hex'), 'Bui Duc Son',          'son.bd2417193@sis.hust.edu.vn',  1, TRUE),
    (13, 'sv_bao',   encode(sha256('123456'::bytea), 'hex'), 'Pham Duc Gia Bao',     'bao.pdg2417101@sis.hust.edu.vn', 1, TRUE),
    (14, 'sv_cong',  encode(sha256('123456'::bytea), 'hex'), 'Pham Le Cong',         'cong.pl2417102@sis.hust.edu.vn', 1, TRUE),
    (15, 'sv_an',    encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van An',        'an.nv2410001@sis.hust.edu.vn',   1, TRUE),
    (16, 'sv_binh',  encode(sha256('123456'::bytea), 'hex'), 'Tran Thi Binh',        'binh.tt2410002@sis.hust.edu.vn', 1, TRUE),
    (17, 'sv_chi',   encode(sha256('123456'::bytea), 'hex'), 'Le Thi Chi',           'chi.lt2410003@sis.hust.edu.vn',  1, TRUE),
    (18, 'sv_dung',  encode(sha256('123456'::bytea), 'hex'), 'Pham Van Dung',        'dung.pv2410004@sis.hust.edu.vn', 1, TRUE),
    (19, 'sv_giang', encode(sha256('123456'::bytea), 'hex'), 'Hoang Minh Giang',     'giang.hm2410005@sis.hust.edu.vn',1, TRUE),
    (20, 'sv_ha',    encode(sha256('123456'::bytea), 'hex'), 'Vu Thu Ha',            'ha.vt2410006@sis.hust.edu.vn',   1, TRUE),
    (21, 'sv_hung',  encode(sha256('123456'::bytea), 'hex'), 'Dang Quoc Hung',       'hung.dq2410007@sis.hust.edu.vn', 1, TRUE),
    (22, 'sv_khanh', encode(sha256('123456'::bytea), 'hex'), 'Bui Ngoc Khanh',       'khanh.bn2410008@sis.hust.edu.vn',1, TRUE),
    (23, 'sv_linh',  encode(sha256('123456'::bytea), 'hex'), 'Do Thanh Linh',        'linh.dt2410009@sis.hust.edu.vn', 1, TRUE),
    (24, 'sv_mai',   encode(sha256('123456'::bytea), 'hex'), 'Ngo Phuong Mai',       'mai.np2410010@sis.hust.edu.vn',  1, TRUE),
    (25, 'sv_nam',   encode(sha256('123456'::bytea), 'hex'), 'Trinh Tuan Nam',       'nam.tt2410011@sis.hust.edu.vn',  1, TRUE),
    (26, 'sv_oanh',  encode(sha256('123456'::bytea), 'hex'), 'Ly Minh Oanh',         'oanh.lm2410012@sis.hust.edu.vn', 1, TRUE);

-- =====================================================================
--  PART 2 — FACULTIES, PROGRAMS, 7 NAMED LECTURERS & 15 NAMED STUDENTS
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
    ('GV001', 5,  1, 'Assoc. Prof.'),
    ('GV002', 6,  1, 'Dr.'),
    ('GV003', 7,  2, 'MSc.'),
    ('GV004', 8,  1, 'Dr.'),
    ('GV005', 9,  3, 'Assoc. Prof.'),
    ('GV006', 10, 2, 'Dr.'),
    ('GV007', 11, 1, 'MSc.');

INSERT INTO students (student_id, user_id, program_id, cohort, dob, gender, academic_status, max_credits_allowed) VALUES
    ('202417193', 12, 1, 'K69', DATE '2006-02-14', 'M', 'ACTIVE', 24),
    ('202417101', 13, 1, 'K69', DATE '2006-05-20', 'M', 'ACTIVE', 24),
    ('202417102', 14, 1, 'K69', DATE '2006-08-11', 'M', 'ACTIVE', 24),
    ('202410001', 15, 2, 'K69', DATE '2006-05-10', 'M', 'ACTIVE', 24),
    ('202410002', 16, 3, 'K69', DATE '2006-08-22', 'F', 'ACTIVE', 24),
    ('202410003', 17, 1, 'K68', DATE '2005-03-12', 'F', 'ACTIVE', 24),
    ('202410004', 18, 2, 'K68', DATE '2005-07-19', 'M', 'ACTIVE', 24),
    ('202410005', 19, 3, 'K68', DATE '2005-11-03', 'F', 'ACTIVE', 24),
    ('202410006', 20, 1, 'K68', DATE '2005-09-25', 'F', 'ACTIVE', 24),
    ('202410007', 21, 2, 'K68', DATE '2005-01-30', 'M', 'ACTIVE', 24),
    ('202410008', 22, 3, 'K69', DATE '2006-04-17', 'M', 'ACTIVE', 24),
    ('202410009', 23, 1, 'K69', DATE '2006-06-21', 'F', 'ACTIVE', 24),
    ('202410010', 24, 2, 'K69', DATE '2006-10-08', 'F', 'ACTIVE', 24),
    ('202410011', 25, 3, 'K67', DATE '2004-12-15', 'M', 'ACTIVE', 24),
    ('202410012', 26, 1, 'K67', DATE '2004-08-04', 'F', 'ACTIVE', 24);

-- =====================================================================
--  PART 3 — BULK LECTURERS (13 extra = 20 total) & BULK STUDENTS (165 extra = 180 total)
-- =====================================================================

INSERT INTO user_accounts (user_id, username, password_hash, full_name, email, role_id, is_active)
SELECT 26 + g,
       'gv' || lpad((7 + g)::text, 3, '0'),
       encode(sha256('123456'::bytea), 'hex'),
       (ARRAY['Nguyen', 'Tran', 'Le', 'Pham', 'Hoang', 'Vu'])[1 + (g % 6)]
         || ' ' || (ARRAY['Van', 'Thi', 'Minh', 'Quoc', 'Thu'])[1 + (g % 5)]
         || ' ' || (ARRAY['Anh', 'Binh', 'Chau', 'Duy', 'Giang', 'Hai', 'Khanh', 'Long'])[1 + (g % 8)],
       'gv' || lpad((7 + g)::text, 3, '0') || '@hust.edu.vn',
       2,
       TRUE
FROM generate_series(1, 13) AS g;

INSERT INTO lecturers (lecturer_id, user_id, faculty_id, title)
SELECT 'GV' || lpad((7 + g)::text, 3, '0'),
       26 + g,
       1 + (g % 3),
       (ARRAY['Dr.', 'MSc.', 'Assoc. Prof.'])[1 + (g % 3)]
FROM generate_series(1, 13) AS g;

INSERT INTO user_accounts (user_id, username, password_hash, full_name, email, role_id, is_active)
SELECT 39 + g,
       'sv_gen_' || lpad(g::text, 3, '0'),
       encode(sha256('123456'::bytea), 'hex'),
       (ARRAY['Nguyen', 'Tran', 'Le', 'Pham', 'Hoang', 'Vu', 'Dang', 'Bui', 'Do', 'Ngo'])[1 + floor(random() * 10)::int]
         || ' ' || (ARRAY['Van', 'Thi', 'Minh', 'Duc', 'Thu', 'Ngoc', 'Quang', 'Thanh'])[1 + floor(random() * 8)::int]
         || ' ' || (ARRAY['An', 'Binh', 'Chi', 'Dung', 'Giang', 'Ha', 'Hung', 'Khanh', 'Linh', 'Mai',
                          'Nam', 'Phuong', 'Quan', 'Son', 'Trang', 'Tuan', 'Vy', 'Yen'])[1 + floor(random() * 18)::int],
       'sv20242' || lpad(g::text, 4, '0') || '@sis.hust.edu.vn',
       1,
       TRUE
FROM generate_series(1, 165) AS g;

INSERT INTO students (student_id, user_id, program_id, cohort, dob, gender, academic_status, max_credits_allowed)
SELECT '20242' || lpad(g::text, 4, '0'),
       39 + g,
       1 + (g % 3),
       (ARRAY['K67', 'K68', 'K69'])[1 + (g % 3)],
       DATE '2004-01-01' + (floor(random() * 900)::int || ' days')::interval,
       CASE WHEN (g % 3) = 0 THEN 'F' ELSE 'M' END,
       'ACTIVE',
       24
FROM generate_series(1, 165) AS g;

-- =====================================================================
--  PART 4 — COURSES (24), CURRICULA, PREREQUISITES
-- =====================================================================

INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight) VALUES
    ('IT1110', 'Introduction to IT',                    1, 3, 0.40, 0.60),
    ('MI1114', 'Calculus I',                            2, 3, 0.30, 0.70),
    ('IT3230', 'C Programming',                         1, 4, 0.40, 0.60),
    ('IT3292', 'Database Systems',                      1, 3, 0.40, 0.60),
    ('IT3290', 'Database Lab',                          1, 2, 0.40, 0.60),
    ('IT3160', 'Introduction to AI',                    1, 3, 0.30, 0.70),
    ('IT3283', 'Computer Architecture',                 1, 4, 0.40, 0.60),
    ('IT2030', 'Technical Writing and Presentation',    1, 3, 0.40, 0.60),
    ('MI1124', 'Calculus II',                           2, 3, 0.30, 0.70),
    ('MI2020', 'Probability and Statistics',            2, 3, 0.40, 0.60),
    ('IT3011', 'Data Structures and Algorithms',        1, 3, 0.40, 0.60),
    ('IT3080', 'Computer Networks',                     1, 3, 0.40, 0.60),
    ('IT3070', 'Operating Systems',                     1, 3, 0.40, 0.60),
    ('IT3170', 'Applied Algorithms',                    1, 2, 0.40, 0.60),
    ('IT4015', 'Introduction to Information Security',  1, 3, 0.40, 0.60),
    ('IT4409', 'Web Technologies',                      1, 3, 0.40, 0.60),
    ('MI1141', 'Linear Algebra',                        2, 4, 0.30, 0.70),
    ('ET2012', 'Digital Electronics',                   3, 3, 0.40, 0.60),
    ('EE2012', 'Signals and Systems',                   3, 3, 0.40, 0.60),
    ('IT3100', 'Object-Oriented Programming',           1, 3, 0.40, 0.60),
    ('IT4082', 'Software Engineering',                  1, 3, 0.40, 0.60),
    ('IT4785', 'Mobile Application Development',        1, 3, 0.40, 0.60),
    ('IT4593', 'Introduction to Distributed Systems',   1, 3, 0.40, 0.60),
    ('IT4863', 'Deep Learning and Applications',        1, 3, 0.40, 0.60);

INSERT INTO curricula (program_id, course_id, recommended_term, is_mandatory) VALUES
    (1, 'IT1110', 1, TRUE),
    (1, 'MI1114', 1, TRUE),
    (1, 'MI1141', 1, TRUE),
    (1, 'MI1124', 2, TRUE),
    (1, 'IT3230', 2, TRUE),
    (1, 'IT2030', 2, TRUE),
    (1, 'ET2012', 2, TRUE),
    (1, 'MI2020', 3, TRUE),
    (1, 'IT3011', 3, TRUE),
    (1, 'IT3100', 3, TRUE),
    (1, 'IT3292', 3, TRUE),
    (1, 'IT3290', 3, TRUE),
    (1, 'IT3283', 3, TRUE),
    (1, 'IT3080', 4, TRUE),
    (1, 'IT3070', 4, TRUE),
    (1, 'IT4082', 4, TRUE),
    (1, 'IT3160', 4, FALSE),
    (1, 'IT3170', 5, FALSE),
    (1, 'IT4015', 5, TRUE),
    (1, 'IT4409', 5, FALSE),
    (1, 'IT4785', 5, FALSE),
    (1, 'IT4593', 6, FALSE),
    (1, 'IT4863', 6, FALSE),
    (2, 'IT1110', 1, TRUE),
    (2, 'MI1114', 1, TRUE),
    (2, 'MI1141', 1, TRUE),
    (2, 'MI1124', 2, TRUE),
    (2, 'IT3230', 2, TRUE),
    (2, 'MI2020', 3, TRUE),
    (2, 'IT3011', 3, TRUE),
    (2, 'IT3100', 3, TRUE),
    (2, 'IT3292', 3, TRUE),
    (2, 'IT3290', 3, TRUE),
    (2, 'IT3070', 4, TRUE),
    (2, 'IT3160', 4, TRUE),
    (2, 'IT4082', 4, TRUE),
    (2, 'IT3170', 5, TRUE),
    (2, 'IT4409', 5, FALSE),
    (2, 'IT4863', 6, FALSE),
    (3, 'IT1110', 1, TRUE),
    (3, 'MI1114', 1, TRUE),
    (3, 'MI1141', 1, TRUE),
    (3, 'MI1124', 2, TRUE),
    (3, 'IT3230', 2, TRUE),
    (3, 'ET2012', 2, TRUE),
    (3, 'EE2012', 3, TRUE),
    (3, 'IT3283', 3, TRUE),
    (3, 'IT3292', 3, TRUE),
    (3, 'IT3290', 3, FALSE),
    (3, 'IT3080', 4, TRUE),
    (3, 'IT3070', 4, TRUE),
    (3, 'IT4015', 5, TRUE),
    (3, 'IT4593', 6, FALSE);

INSERT INTO course_prerequisites (course_id, prereq_course_id) VALUES
    ('IT3230', 'IT1110'),
    ('IT3292', 'IT1110'),
    ('IT3290', 'IT1110'),
    ('IT3283', 'IT1110'),
    ('IT3160', 'IT3230'),
    ('MI1124', 'MI1114'),
    ('IT3011', 'IT3230'),
    ('IT3170', 'IT3011'),
    ('IT3100', 'IT3230'),
    ('IT4082', 'IT3100'),
    ('IT4785', 'IT3100'),
    ('IT4593', 'IT3080'),
    ('IT4863', 'IT3160'),
    ('EE2012', 'MI1114');

-- =====================================================================
--  PART 5 — SEMESTERS (5), ROOMS (20), CLASS SECTIONS (109), SCHEDULES
-- =====================================================================

INSERT INTO semesters (semester_id, semester_name, start_date, end_date, reg_start, reg_end, tuition_per_credit, is_current) VALUES
    ('20241', 'Semester 2024.1', DATE '2024-09-02', DATE '2025-01-12',
     TIMESTAMP '2024-08-01 08:00:00', TIMESTAMP '2024-09-10 23:59:59', 700000, FALSE),
    ('20242', 'Semester 2024.2', DATE '2025-02-03', DATE '2025-06-28',
     TIMESTAMP '2025-01-05 08:00:00', TIMESTAMP '2025-01-25 23:59:59', 700000, FALSE),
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

INSERT INTO rooms (room_id, building, capacity)
SELECT 'R-' || (100 + g),
       CASE WHEN g <= 5 THEN 'B1' WHEN g <= 10 THEN 'D9' ELSE 'TC' END,
       80
FROM generate_series(1, 15) AS g;

INSERT INTO class_sections (section_id, section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status) VALUES
    (1,   '151001', 'IT1110', '20251', 'GV001', 'B1-301', 50, 5, 'CLOSED'),
    (2,   '151002', 'MI1114', '20251', 'GV003', 'TC-205', 40, 5, 'CLOSED'),
    (3,   '151003', 'IT3230', '20251', 'GV002', 'D9-401', 45, 5, 'CLOSED'),
    (101, '152001', 'IT3292', '20261', 'GV001', 'B1-301', 3,  2, 'OPEN'),
    (102, '152002', 'IT3292', '20261', 'GV002', 'B1-302', 40, 0, 'OPEN'),
    (103, '152003', 'IT3290', '20261', 'GV002', 'D9-401', 30, 0, 'OPEN'),
    (104, '152004', 'IT3160', '20261', 'GV002', 'D9-401', 30, 0, 'OPEN'),
    (105, '152005', 'IT2030', '20261', 'GV003', 'TC-205', 35, 5, 'OPEN'),
    (106, '152006', 'IT3283', '20261', 'GV001', 'B1-301', 40, 0, 'OPEN'),
    (107, '152007', 'IT3100', '20261', 'GV004', 'R-113',  60, 0, 'OPEN'),
    (108, '152008', 'IT4082', '20261', 'GV005', 'R-114',  60, 0, 'OPEN'),
    (109, '152009', 'MI1141', '20261', 'GV006', 'R-115',  60, 0, 'OPEN'),
    (110, '152010', 'ET2012', '20261', 'GV007', 'C7-102', 25, 0, 'OPEN');

INSERT INTO schedules (section_id, day_of_week, start_period, end_period) VALUES
    (1,   1, 1, 3),
    (2,   2, 1, 3),
    (3,   3, 1, 4),
    (101, 1, 1, 3),
    (102, 3, 1, 3),
    (103, 1, 2, 4),
    (104, 2, 1, 3),
    (105, 4, 4, 6),
    (106, 5, 1, 4),
    (107, 1, 4, 6),
    (108, 2, 4, 6),
    (109, 3, 4, 6),
    (110, 5, 5, 7);

INSERT INTO class_sections (section_id, section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status)
SELECT 201 + s_idx * 24 + k,
       '14' || (s_idx + 1) || lpad((k + 1)::text, 3, '0'),
       (ARRAY['IT1110','MI1114','IT3230','IT3292','IT3290','IT3160','IT3283','IT2030',
              'MI1124','MI2020','IT3011','IT3080','IT3070','IT3170','IT4015','IT4409',
              'MI1141','ET2012','EE2012','IT3100','IT4082','IT4785','IT4593','IT4863'])[1 + k],
       (ARRAY['20241', '20242', '20252'])[1 + s_idx],
       'GV' || lpad((1 + (k % 20))::text, 3, '0'),
       'R-' || (101 + (k % 15)),
       80,
       5,
       'CLOSED'
FROM generate_series(0, 2) AS s_idx,
     generate_series(0, 23) AS k;

INSERT INTO schedules (section_id, day_of_week, start_period, end_period)
SELECT 201 + s_idx * 24 + k,
       1 + (k % 6),
       1 + (k / 6) * 3,
       3 + (k / 6) * 3
FROM generate_series(0, 2) AS s_idx,
     generate_series(0, 23) AS k;

INSERT INTO class_sections (section_id, section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status)
SELECT 273 + k,
       '1511' || lpad((k + 1)::text, 2, '0'),
       (ARRAY['MI1124','MI2020','IT3011','IT3080','IT3070','IT3170',
              'IT4015','IT4409','MI1141','ET2012','EE2012','IT3100'])[1 + k],
       '20251',
       'GV' || lpad((4 + k)::text, 3, '0'),
       'R-' || (101 + k),
       80,
       5,
       'CLOSED'
FROM generate_series(0, 11) AS k;

INSERT INTO schedules (section_id, day_of_week, start_period, end_period)
SELECT 273 + k,
       1 + (k % 6),
       4 + (k / 6) * 3,
       6 + (k / 6) * 3
FROM generate_series(0, 11) AS k;

INSERT INTO class_sections (section_id, section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status)
SELECT 285 + k,
       '1521' || lpad((k + 1)::text, 2, '0'),
       (ARRAY['MI1124','MI2020','IT3011','IT3080','IT3070','IT3170',
              'IT4015','IT4409','IT4785','IT4593','IT4863','EE2012'])[1 + k],
       '20261',
       'GV' || lpad((8 + k)::text, 3, '0'),
       'R-' || (101 + k),
       80,
       0,
       'OPEN'
FROM generate_series(0, 11) AS k;

INSERT INTO schedules (section_id, day_of_week, start_period, end_period)
SELECT 285 + k,
       1 + (k % 6),
       10 - (k / 6) * 3,
       12 - (k / 6) * 3
FROM generate_series(0, 11) AS k;

-- =====================================================================
--  PART 6 — NAMED DEMO REGISTRATIONS (77), GRADES, TUITIONS & PAYMENTS
-- =====================================================================

INSERT INTO registrations (registration_id, student_id, section_id, status) VALUES
    (1,  '202417193', 1,   'REGISTERED'),
    (2,  '202417193', 2,   'REGISTERED'),
    (3,  '202417193', 3,   'REGISTERED'),
    (4,  '202417101', 1,   'REGISTERED'),
    (5,  '202417101', 2,   'REGISTERED'),
    (6,  '202417102', 1,   'REGISTERED'),
    (7,  '202417102', 2,   'REGISTERED'),
    (8,  '202410001', 1,   'REGISTERED'),
    (9,  '202410001', 2,   'REGISTERED'),
    (10, '202410002', 1,   'REGISTERED'),
    (11, '202410002', 2,   'REGISTERED'),
    (12, '202410002', 3,   'REGISTERED'),
    (13, '202410001', 101, 'REGISTERED'),
    (14, '202417193', 101, 'REGISTERED'),
    (15, '202417193', 105, 'REGISTERED'),
    (16, '202417193', 241, 'REGISTERED'),
    (17, '202417193', 242, 'REGISTERED'),
    (18, '202417193', 257, 'REGISTERED'),
    (19, '202417193', 258, 'REGISTERED'),
    (20, '202417101', 241, 'REGISTERED'),
    (21, '202417101', 242, 'REGISTERED'),
    (22, '202417101', 257, 'REGISTERED'),
    (23, '202417101', 258, 'REGISTERED'),
    (24, '202417102', 241, 'REGISTERED'),
    (25, '202417102', 242, 'REGISTERED'),
    (26, '202417102', 257, 'REGISTERED'),
    (27, '202417102', 258, 'REGISTERED'),
    (28, '202410003', 225, 'REGISTERED'),
    (29, '202410003', 273, 'REGISTERED'),
    (30, '202410003', 257, 'REGISTERED'),
    (31, '202410003', 268, 'REGISTERED'),
    (32, '202410003', 107, 'REGISTERED'),
    (33, '202410004', 226, 'REGISTERED'),
    (34, '202410004', 274, 'REGISTERED'),
    (35, '202410004', 258, 'REGISTERED'),
    (36, '202410004', 269, 'REGISTERED'),
    (37, '202410004', 108, 'REGISTERED'),
    (38, '202410005', 227, 'REGISTERED'),
    (39, '202410005', 275, 'REGISTERED'),
    (40, '202410005', 259, 'REGISTERED'),
    (41, '202410005', 270, 'REGISTERED'),
    (42, '202410005', 109, 'REGISTERED'),
    (43, '202410006', 228, 'REGISTERED'),
    (44, '202410006', 276, 'REGISTERED'),
    (45, '202410006', 260, 'REGISTERED'),
    (46, '202410006', 271, 'REGISTERED'),
    (47, '202410006', 110, 'REGISTERED'),
    (48, '202410007', 229, 'REGISTERED'),
    (49, '202410007', 277, 'REGISTERED'),
    (50, '202410007', 261, 'REGISTERED'),
    (51, '202410007', 268, 'REGISTERED'),
    (52, '202410007', 107, 'REGISTERED'),
    (53, '202410008', 230, 'REGISTERED'),
    (54, '202410008', 278, 'REGISTERED'),
    (55, '202410008', 262, 'REGISTERED'),
    (56, '202410008', 269, 'REGISTERED'),
    (57, '202410008', 108, 'REGISTERED'),
    (58, '202410009', 231, 'REGISTERED'),
    (59, '202410009', 273, 'REGISTERED'),
    (60, '202410009', 257, 'REGISTERED'),
    (61, '202410009', 270, 'REGISTERED'),
    (62, '202410009', 109, 'REGISTERED'),
    (63, '202410010', 232, 'REGISTERED'),
    (64, '202410010', 274, 'REGISTERED'),
    (65, '202410010', 258, 'REGISTERED'),
    (66, '202410010', 271, 'REGISTERED'),
    (67, '202410010', 110, 'REGISTERED'),
    (68, '202410011', 225, 'REGISTERED'),
    (69, '202410011', 275, 'REGISTERED'),
    (70, '202410011', 259, 'REGISTERED'),
    (71, '202410011', 268, 'REGISTERED'),
    (72, '202410011', 107, 'REGISTERED'),
    (73, '202410012', 226, 'REGISTERED'),
    (74, '202410012', 276, 'REGISTERED'),
    (75, '202410012', 260, 'REGISTERED'),
    (76, '202410012', 269, 'REGISTERED'),
    (77, '202410012', 108, 'REGISTERED');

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

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status, locked_by, locked_at)
SELECT r.registration_id,
       CASE WHEN cs.semester_id <> '20261' THEN ROUND((6.5 + (r.registration_id % 7) * 0.45)::numeric, 1) ELSE 7.5 END,
       CASE WHEN cs.semester_id <> '20261' THEN ROUND((6.8 + (r.registration_id % 6) * 0.45)::numeric, 1) ELSE NULL END,
       c.midterm_weight,
       c.final_weight,
       CASE WHEN cs.semester_id <> '20261' THEN 'LOCKED' ELSE 'DRAFT' END,
       CASE WHEN cs.semester_id <> '20261' THEN 2 ELSE NULL END,
       CASE WHEN cs.semester_id <> '20261' THEN TIMESTAMP '2026-07-05 10:00:00' ELSE NULL END
FROM   registrations r
JOIN   class_sections cs ON cs.section_id = r.section_id
JOIN   courses c         ON c.course_id   = cs.course_id
WHERE  r.registration_id BETWEEN 16 AND 77;

DO $$
DECLARE
    rec RECORD;
BEGIN
    FOR rec IN
        SELECT DISTINCT r.student_id, cs.semester_id
        FROM   registrations r
        JOIN   class_sections cs ON cs.section_id = r.section_id
        WHERE  r.registration_id <= 77
        ORDER  BY r.student_id, cs.semester_id
    LOOP
        PERFORM fn_recalculate_tuition(rec.student_id, rec.semester_id);
    END LOOP;
END $$;

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, total_amount, 'BANK_TRANSFER', 4, 'Full tuition ' || semester_id
FROM   tuitions
WHERE  student_id NOT LIKE '20242%'
  AND  semester_id IN ('20242', '20251', '20252')
  AND  NOT (student_id = '202410001' AND semester_id = '20251')
  AND  NOT (student_id = '202410011' AND semester_id = '20252')
  AND  NOT (student_id = '202410012' AND semester_id = '20251');

UPDATE tuitions
SET    paid_amount = total_amount,
       status      = 'PAID'
WHERE  student_id NOT LIKE '20242%'
  AND  semester_id IN ('20242', '20251', '20252')
  AND  NOT (student_id = '202410001' AND semester_id = '20251')
  AND  NOT (student_id = '202410011' AND semester_id = '20252')
  AND  NOT (student_id = '202410012' AND semester_id = '20251');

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

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, total_amount / 2, 'ONLINE', 4, 'Partial payment 20251'
FROM   tuitions
WHERE  semester_id = '20251'
  AND  student_id  = '202410012';

UPDATE tuitions
SET    paid_amount = total_amount / 2,
       status      = 'PARTIAL'
WHERE  semester_id = '20251'
  AND  student_id  = '202410012';

-- =====================================================================
--  PART 7 — BULK REGISTRATIONS (1,560 extra = 1,637 total), GRADES, TUITIONS, PAYMENTS
-- =====================================================================

SELECT setval(pg_get_serial_sequence('registrations', 'registration_id'), 77);

INSERT INTO registrations (student_id, section_id, status)
SELECT '20242' || lpad(g::text, 4, '0'), sec_id, 'REGISTERED'
FROM generate_series(1, 165) AS g
CROSS JOIN LATERAL (
    VALUES
        (201 + (g % 24)),
        (201 + ((g + 7) % 24)),
        (225 + ((g + 1) % 24)),
        (225 + ((g + 9) % 24)),
        (273 + (g % 12)),
        (273 + ((g + 5) % 12)),
        (249 + ((g + 3) % 24)),
        (249 + ((g + 11) % 24))
) AS s(sec_id);

INSERT INTO registrations (student_id, section_id, status)
SELECT '20242' || lpad(g::text, 4, '0'), sec_id, 'REGISTERED'
FROM generate_series(1, 120) AS g
CROSS JOIN LATERAL (
    VALUES
        (285 + (g % 12)),
        (285 + ((g + 6) % 12))
) AS s(sec_id);

INSERT INTO grades (registration_id, midterm_score, final_score, midterm_weight, final_weight, status, locked_by, locked_at)
SELECT r.registration_id,
       CASE
           WHEN cs.semester_id <> '20261' THEN
               CASE WHEN (r.registration_id % 11) = 0
                    THEN ROUND((2.0 + random() * 1.8)::numeric, 1)
                    ELSE ROUND((5.0 + random() * 5.0)::numeric, 1)
               END
           ELSE ROUND((5.5 + random() * 4.0)::numeric, 1)
       END,
       CASE
           WHEN cs.semester_id <> '20261' THEN
               CASE WHEN (r.registration_id % 11) = 0
                    THEN ROUND((2.0 + random() * 1.8)::numeric, 1)
                    ELSE ROUND((4.5 + random() * 5.5)::numeric, 1)
               END
           ELSE NULL
       END,
       c.midterm_weight,
       c.final_weight,
       CASE WHEN cs.semester_id <> '20261' THEN 'LOCKED' ELSE 'DRAFT' END,
       CASE WHEN cs.semester_id <> '20261' THEN 2 ELSE NULL END,
       CASE WHEN cs.semester_id <> '20261' THEN TIMESTAMP '2026-07-05 10:00:00' ELSE NULL END
FROM   registrations r
JOIN   class_sections cs ON cs.section_id = r.section_id
JOIN   courses c         ON c.course_id   = cs.course_id
WHERE  r.registration_id > 77;

INSERT INTO tuitions (student_id, semester_id, total_credits, rate_per_credit, total_amount, paid_amount, status)
SELECT r.student_id,
       cs.semester_id,
       SUM(c.credits)::INT                                     AS total_credits,
       sem.tuition_per_credit                                  AS rate_per_credit,
       SUM(c.credits)::BIGINT * sem.tuition_per_credit         AS total_amount,
       CASE
           WHEN cs.semester_id = '20261' THEN 0
           WHEN ((ROW_NUMBER() OVER (ORDER BY r.student_id, cs.semester_id)) % 20) = 0 THEN 0
           WHEN ((ROW_NUMBER() OVER (ORDER BY r.student_id, cs.semester_id)) % 10) = 0
                THEN (SUM(c.credits)::BIGINT * sem.tuition_per_credit) / 2
           ELSE SUM(c.credits)::BIGINT * sem.tuition_per_credit
       END                                                     AS paid_amount,
       CASE
           WHEN cs.semester_id = '20261' THEN 'UNPAID'
           WHEN ((ROW_NUMBER() OVER (ORDER BY r.student_id, cs.semester_id)) % 20) = 0 THEN 'UNPAID'
           WHEN ((ROW_NUMBER() OVER (ORDER BY r.student_id, cs.semester_id)) % 10) = 0 THEN 'PARTIAL'
           ELSE 'PAID'
       END                                                     AS status
FROM   registrations r
JOIN   class_sections cs ON cs.section_id   = r.section_id
JOIN   courses c         ON c.course_id     = cs.course_id
JOIN   semesters sem     ON sem.semester_id = cs.semester_id
WHERE  r.student_id LIKE '20242%'
  AND  r.status = 'REGISTERED'
GROUP  BY r.student_id, cs.semester_id, sem.tuition_per_credit;

INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT t.tuition_id,
       t.paid_amount,
       CASE WHEN (t.tuition_id % 3) = 0 THEN 'ONLINE'
            WHEN (t.tuition_id % 3) = 1 THEN 'BANK_TRANSFER'
            ELSE 'CASH' END,
       4,
       'Tuition payment ' || t.semester_id
FROM   tuitions t
WHERE  t.student_id LIKE '20242%'
  AND  t.paid_amount > 0;

-- =====================================================================
--  PART 8 — SYNC SEQUENCES & ANALYZE PLANNER STATS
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
--  PART 9 — QUICK CHECK (Verify >= 1,000 Rows & Demo State)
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
WHERE  s.student_id LIKE '20241%'
ORDER  BY s.student_id;
