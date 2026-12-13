-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  01 — Schema Definition (18 Tables: 16 Core Entities + Prerequisites + Audit)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
-- =====================================================================
SET client_min_messages = warning;

DROP TABLE IF EXISTS audit_logs           CASCADE;
DROP TABLE IF EXISTS payments             CASCADE;
DROP TABLE IF EXISTS tuitions             CASCADE;
DROP TABLE IF EXISTS grades               CASCADE;
DROP TABLE IF EXISTS registrations        CASCADE;
DROP TABLE IF EXISTS schedules            CASCADE;
DROP TABLE IF EXISTS class_sections       CASCADE;
DROP TABLE IF EXISTS rooms                CASCADE;
DROP TABLE IF EXISTS semesters            CASCADE;
DROP TABLE IF EXISTS course_prerequisites CASCADE;
DROP TABLE IF EXISTS curricula            CASCADE;
DROP TABLE IF EXISTS courses              CASCADE;
DROP TABLE IF EXISTS lecturers            CASCADE;
DROP TABLE IF EXISTS students             CASCADE;
DROP TABLE IF EXISTS programs             CASCADE;
DROP TABLE IF EXISTS faculties            CASCADE;
DROP TABLE IF EXISTS user_accounts        CASCADE;
DROP TABLE IF EXISTS roles                CASCADE;

-- =====================================================================
--  PART 1 — ACTORS (roles, user_accounts, faculties, programs, students, lecturers)
-- =====================================================================

CREATE TABLE roles (
    role_id     SERIAL       PRIMARY KEY,
    role_name   VARCHAR(30)  NOT NULL UNIQUE,   -- STUDENT | LECTURER | ACADEMIC_AFFAIRS | FACULTY_STAFF | FINANCE | ADMIN
    description TEXT
);

CREATE TABLE user_accounts (
    user_id       SERIAL       PRIMARY KEY,
    username      VARCHAR(50)  NOT NULL UNIQUE,
    password_hash VARCHAR(64)  NOT NULL,        -- SHA-256 hex (64 chars)
    full_name     VARCHAR(100) NOT NULL,
    email         VARCHAR(100) NOT NULL UNIQUE,
    role_id       INT          NOT NULL,
    is_active     BOOLEAN      NOT NULL DEFAULT TRUE,
    created_at    TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_user_role
        FOREIGN KEY (role_id)
        REFERENCES roles(role_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE faculties (
    faculty_id   SERIAL       PRIMARY KEY,
    faculty_code VARCHAR(15)  NOT NULL UNIQUE,
    faculty_name VARCHAR(100) NOT NULL
);

CREATE TABLE programs (
    program_id             SERIAL       PRIMARY KEY,
    program_code           VARCHAR(20)  NOT NULL UNIQUE,
    program_name           VARCHAR(120) NOT NULL,
    faculty_id             INT          NOT NULL,
    total_credits_required INT          NOT NULL CHECK (total_credits_required > 0),

    CONSTRAINT fk_program_faculty
        FOREIGN KEY (faculty_id)
        REFERENCES faculties(faculty_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE students (
    student_id          VARCHAR(10) PRIMARY KEY,
    user_id             INT         NOT NULL UNIQUE,
    program_id          INT         NOT NULL,
    cohort              VARCHAR(10) NOT NULL,
    dob                 DATE,
    gender              CHAR(1)     CHECK (gender IN ('M', 'F')),
    academic_status     VARCHAR(20) NOT NULL DEFAULT 'ACTIVE'
                                    CHECK (academic_status IN ('ACTIVE', 'WARNING_1', 'WARNING_2', 'WARNING_3', 'DISMISSED', 'GRADUATED')),
    max_credits_allowed INT         NOT NULL DEFAULT 24 CHECK (max_credits_allowed > 0),

    CONSTRAINT fk_student_user
        FOREIGN KEY (user_id)
        REFERENCES user_accounts(user_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_student_program
        FOREIGN KEY (program_id)
        REFERENCES programs(program_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE lecturers (
    lecturer_id VARCHAR(10) PRIMARY KEY,
    user_id     INT         NOT NULL UNIQUE,
    faculty_id  INT         NOT NULL,
    title       VARCHAR(50),

    CONSTRAINT fk_lecturer_user
        FOREIGN KEY (user_id)
        REFERENCES user_accounts(user_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_lecturer_faculty
        FOREIGN KEY (faculty_id)
        REFERENCES faculties(faculty_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

-- =====================================================================
--  PART 2 — ACADEMICS (courses, curricula, course_prerequisites)
-- =====================================================================

CREATE TABLE courses (
    course_id      VARCHAR(10)  PRIMARY KEY,
    course_name    VARCHAR(120) NOT NULL,
    faculty_id     INT          NOT NULL,
    credits        SMALLINT     NOT NULL CHECK (credits > 0),
    midterm_weight NUMERIC(3,2) NOT NULL DEFAULT 0.40 CHECK (midterm_weight >= 0 AND midterm_weight <= 1),
    final_weight   NUMERIC(3,2) NOT NULL DEFAULT 0.60 CHECK (final_weight >= 0 AND final_weight <= 1),

    CONSTRAINT fk_course_faculty
        FOREIGN KEY (faculty_id)
        REFERENCES faculties(faculty_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_course_weights
        CHECK (midterm_weight + final_weight = 1.00)
);

CREATE TABLE curricula (
    program_id       INT         NOT NULL,
    course_id        VARCHAR(10) NOT NULL,
    recommended_term SMALLINT    NOT NULL CHECK (recommended_term > 0),
    is_mandatory     BOOLEAN     NOT NULL DEFAULT TRUE,

    PRIMARY KEY (program_id, course_id),

    CONSTRAINT fk_curriculum_program
        FOREIGN KEY (program_id)
        REFERENCES programs(program_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_curriculum_course
        FOREIGN KEY (course_id)
        REFERENCES courses(course_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE
);

CREATE TABLE course_prerequisites (
    course_id        VARCHAR(10) NOT NULL,
    prereq_course_id VARCHAR(10) NOT NULL,

    PRIMARY KEY (course_id, prereq_course_id),

    CONSTRAINT fk_prereq_course
        FOREIGN KEY (course_id)
        REFERENCES courses(course_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_prereq_required
        FOREIGN KEY (prereq_course_id)
        REFERENCES courses(course_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT chk_no_self_prereq
        CHECK (course_id <> prereq_course_id)
);

-- =====================================================================
--  PART 3 — SCHEDULING (semesters, rooms, class_sections, schedules)
-- =====================================================================

CREATE TABLE semesters (
    semester_id        VARCHAR(6)  PRIMARY KEY,
    semester_name      VARCHAR(50) NOT NULL,
    start_date         DATE        NOT NULL,
    end_date           DATE        NOT NULL,
    reg_start          TIMESTAMP   NOT NULL,
    reg_end            TIMESTAMP   NOT NULL,
    tuition_per_credit BIGINT      NOT NULL CHECK (tuition_per_credit > 0),
    is_current         BOOLEAN     NOT NULL DEFAULT FALSE,

    CONSTRAINT chk_semester_dates CHECK (end_date > start_date),
    CONSTRAINT chk_reg_window     CHECK (reg_end > reg_start)
);

CREATE TABLE rooms (
    room_id  VARCHAR(15) PRIMARY KEY,
    building VARCHAR(30) NOT NULL,
    capacity INT         NOT NULL CHECK (capacity > 0)
);

CREATE TABLE class_sections (
    section_id   SERIAL      PRIMARY KEY,
    section_code VARCHAR(20) NOT NULL UNIQUE,
    course_id    VARCHAR(10) NOT NULL,
    semester_id  VARCHAR(6)  NOT NULL,
    lecturer_id  VARCHAR(10),
    room_id      VARCHAR(15),
    max_capacity INT         NOT NULL CHECK (max_capacity > 0),
    min_capacity INT         NOT NULL DEFAULT 5 CHECK (min_capacity >= 0),
    status       VARCHAR(20) NOT NULL DEFAULT 'OPEN'
                             CHECK (status IN ('PROPOSED', 'OPEN', 'CLOSED', 'CANCELLED')),
    created_at   TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at   TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_section_course
        FOREIGN KEY (course_id)
        REFERENCES courses(course_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_section_semester
        FOREIGN KEY (semester_id)
        REFERENCES semesters(semester_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_section_lecturer
        FOREIGN KEY (lecturer_id)
        REFERENCES lecturers(lecturer_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_section_room
        FOREIGN KEY (room_id)
        REFERENCES rooms(room_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_section_min_max
        CHECK (min_capacity <= max_capacity)
);

CREATE TABLE schedules (
    schedule_id  SERIAL   PRIMARY KEY,
    section_id   INT      NOT NULL,
    day_of_week  SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
    start_period SMALLINT NOT NULL CHECK (start_period BETWEEN 1 AND 12),
    end_period   SMALLINT NOT NULL CHECK (end_period BETWEEN 1 AND 12),

    CONSTRAINT fk_schedule_section
        FOREIGN KEY (section_id)
        REFERENCES class_sections(section_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT chk_schedule_periods
        CHECK (end_period >= start_period)
);

-- =====================================================================
--  PART 4 — TRANSACTIONS & AUDIT (registrations, grades, tuitions, payments, audit_logs)
-- =====================================================================

CREATE TABLE registrations (
    registration_id SERIAL      PRIMARY KEY,
    student_id      VARCHAR(10) NOT NULL,
    section_id      INT         NOT NULL,
    course_id       VARCHAR(10) NOT NULL,
    semester_id     VARCHAR(6)  NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'REGISTERED'
                                CHECK (status IN ('REGISTERED', 'DROPPED', 'CANCELLED')),
    registered_at   TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_reg_student
        FOREIGN KEY (student_id)
        REFERENCES students(student_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_reg_section
        FOREIGN KEY (section_id)
        REFERENCES class_sections(section_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_reg_course
        FOREIGN KEY (course_id)
        REFERENCES courses(course_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_reg_semester
        FOREIGN KEY (semester_id)
        REFERENCES semesters(semester_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE grades (
    grade_id        SERIAL       PRIMARY KEY,
    registration_id INT          NOT NULL UNIQUE,
    midterm_score   NUMERIC(4,2) CHECK (midterm_score BETWEEN 0 AND 10),
    final_score     NUMERIC(4,2) CHECK (final_score BETWEEN 0 AND 10),
    midterm_weight  NUMERIC(3,2) NOT NULL CHECK (midterm_weight >= 0 AND midterm_weight <= 1),
    final_weight    NUMERIC(3,2) NOT NULL CHECK (final_weight >= 0 AND final_weight <= 1),
    total_score     NUMERIC(4,2) CHECK (total_score BETWEEN 0 AND 10),
    letter_grade    VARCHAR(2),
    grade_point     NUMERIC(3,2) CHECK (grade_point BETWEEN 0 AND 4),
    status          VARCHAR(20)  NOT NULL DEFAULT 'DRAFT'
                                 CHECK (status IN ('DRAFT', 'SUBMITTED', 'LOCKED')),
    locked_by       INT,
    locked_at       TIMESTAMP,
    updated_at      TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_grade_registration
        FOREIGN KEY (registration_id)
        REFERENCES registrations(registration_id)
        ON UPDATE CASCADE
        ON DELETE CASCADE,

    CONSTRAINT fk_grade_locked_by
        FOREIGN KEY (locked_by)
        REFERENCES user_accounts(user_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT chk_grade_weights
        CHECK (midterm_weight + final_weight = 1.00)
);

CREATE TABLE tuitions (
    tuition_id      SERIAL      PRIMARY KEY,
    student_id      VARCHAR(10) NOT NULL,
    semester_id     VARCHAR(6)  NOT NULL,
    total_credits   INT         NOT NULL DEFAULT 0 CHECK (total_credits >= 0),
    rate_per_credit BIGINT      NOT NULL CHECK (rate_per_credit > 0),
    total_amount    BIGINT      NOT NULL DEFAULT 0 CHECK (total_amount >= 0),
    paid_amount     BIGINT      NOT NULL DEFAULT 0 CHECK (paid_amount >= 0),
    status          VARCHAR(20) NOT NULL DEFAULT 'UNPAID'
                                CHECK (status IN ('UNPAID', 'PARTIAL', 'PAID')),
    updated_at      TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_tuition_student
        FOREIGN KEY (student_id)
        REFERENCES students(student_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_tuition_semester
        FOREIGN KEY (semester_id)
        REFERENCES semesters(semester_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT uq_tuition_student_sem
        UNIQUE (student_id, semester_id)
);

CREATE TABLE payments (
    payment_id     SERIAL      PRIMARY KEY,
    tuition_id     INT         NOT NULL,
    amount         BIGINT      NOT NULL CHECK (amount > 0),
    payment_method VARCHAR(30) NOT NULL DEFAULT 'BANK_TRANSFER'
                               CHECK (payment_method IN ('CASH', 'BANK_TRANSFER', 'ONLINE')),
    paid_at        TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    recorded_by    INT,
    note           TEXT,

    CONSTRAINT fk_payment_tuition
        FOREIGN KEY (tuition_id)
        REFERENCES tuitions(tuition_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT,

    CONSTRAINT fk_payment_recorded_by
        FOREIGN KEY (recorded_by)
        REFERENCES user_accounts(user_id)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);

CREATE TABLE audit_logs (
    log_id        SERIAL      PRIMARY KEY,
    table_name    VARCHAR(50) NOT NULL,
    action        VARCHAR(20) NOT NULL,         -- INSERT | UPDATE | DELETE
    record_id     VARCHAR(50) NOT NULL,
    actor_user_id INT,
    detail        TEXT,
    created_at    TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- =====================================================================
--  QUICK CHECK — Verify 18 Tables Created
-- =====================================================================
SELECT table_name
FROM   information_schema.tables
WHERE  table_schema = 'public'
  AND  table_type = 'BASE TABLE'
ORDER  BY table_name;
