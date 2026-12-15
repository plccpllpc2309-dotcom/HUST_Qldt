# Data Model: Academic Management System Database (HUST QLDT)

**Feature**: `001-academic-management`
**DBMS**: PostgreSQL 18 (compatible with PostgreSQL 14+)
**Database Name**: `academic_mgmt`
**Normalization Target**: 3NF / BCNF
**Source Reference**: `Database Lab 1st Presentation (3).pdf` — Slide 15 (16 Core Entities & Key Relationships) + Slide 13 (Audit Logs)

---

## 1. Entity Mapping to Presentation Slide 15

All **16 Core Entities** from Slide 15 are implemented as normalized relational tables, plus 2 supporting tables (`course_prerequisites` for the self-referencing relationship on Slide 15, and `audit_logs` from Slide 13 & Week 7):

| # | Slide 15 Category | Presentation Entity | PostgreSQL Table | Primary Key |
|---|---|---|---|---|
| 1 | Actors | Role | `roles` | `role_id` |
| 2 | Actors | User Account | `user_accounts` | `user_id` |
| 3 | Actors | Student | `students` | `student_id` |
| 4 | Actors | Lecturer | `lecturers` | `lecturer_id` |
| 5 | Academics | Faculty | `faculties` | `faculty_id` |
| 6 | Academics | Program | `programs` | `program_id` |
| 7 | Academics | Course | `courses` | `course_id` |
| 8 | Academics | Curriculum | `curricula` | `(program_id, course_id)` |
| 9 | Scheduling | Semester | `semesters` | `semester_id` |
| 10 | Scheduling | Room | `rooms` | `room_id` |
| 11 | Scheduling | Class Section | `class_sections` | `section_id` |
| 12 | Scheduling | Schedule | `schedules` | `schedule_id` |
| 13 | Transactions | Registration | `registrations` | `registration_id` |
| 14 | Transactions | Grade | `grades` | `grade_id` |
| 15 | Transactions | Tuition | `tuitions` | `tuition_id` |
| 16 | Transactions | Payment | `payments` | `payment_id` |
| 17 | Relationship (Slide 15) | Course Prerequisite (Course ↔ Course) | `course_prerequisites` | `(course_id, prereq_course_id)` |
| 18 | Admin (Slide 13, Week 7) | Audit Log | `audit_logs` | `log_id` |

---

## 2. Entity-Relationship Overview

```mermaid
erDiagram
    roles ||--o{ user_accounts : "assigns"
    user_accounts ||--o| students : "profile"
    user_accounts ||--o| lecturers : "profile"
    faculties ||--o{ programs : "offers"
    faculties ||--o{ lecturers : "employs"
    faculties ||--o{ courses : "manages"
    programs ||--o{ students : "enrolls"
    programs ||--o{ curricula : "contains"
    courses ||--o{ curricula : "included_in"
    courses ||--o{ course_prerequisites : "requires"
    courses ||--o{ course_prerequisites : "prerequisite_of"
    courses ||--o{ class_sections : "opens"
    semesters ||--o{ class_sections : "hosts"
    lecturers ||--o{ class_sections : "teaches"
    rooms ||--o{ class_sections : "assigned_to"
    class_sections ||--o{ schedules : "scheduled_at"
    students ||--o{ registrations : "enrolls"
    class_sections ||--o{ registrations : "has"
    registrations ||--o| grades : "evaluated_by"
    students ||--o{ tuitions : "billed"
    semesters ||--o{ tuitions : "for"
    tuitions ||--o{ payments : "settled_by"
```

---

## 3. Table Definitions & Constraints (`sql/01_schema.sql`)

### 3.1 Actors
- **`roles`**: `role_id SERIAL PK`, `role_name VARCHAR(30) UNIQUE NOT NULL`, `description TEXT`.
- **`user_accounts`**: `user_id SERIAL PK`, `username VARCHAR(50) UNIQUE NOT NULL`, `password_hash VARCHAR(64) NOT NULL`, `full_name VARCHAR(100) NOT NULL`, `email VARCHAR(100) UNIQUE NOT NULL`, `role_id INT NOT NULL FK -> roles`, `is_active BOOLEAN NOT NULL DEFAULT TRUE`, `created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`.
- **`students`**: `student_id VARCHAR(10) PK`, `user_id INT UNIQUE NOT NULL FK -> user_accounts`, `program_id INT NOT NULL FK -> programs`, `cohort VARCHAR(10) NOT NULL`, `dob DATE`, `gender CHAR(1) CHECK (gender IN ('M', 'F'))`, `academic_status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE' CHECK (academic_status IN ('ACTIVE','WARNING_1','WARNING_2','WARNING_3','DISMISSED','GRADUATED'))`, `max_credits_allowed INT NOT NULL DEFAULT 24 CHECK (max_credits_allowed > 0)`.
- **`lecturers`**: `lecturer_id VARCHAR(10) PK`, `user_id INT UNIQUE NOT NULL FK -> user_accounts`, `faculty_id INT NOT NULL FK -> faculties`, `title VARCHAR(50)`.

### 3.2 Academics
- **`faculties`**: `faculty_id SERIAL PK`, `faculty_code VARCHAR(15) UNIQUE NOT NULL`, `faculty_name VARCHAR(100) NOT NULL`.
- **`programs`**: `program_id SERIAL PK`, `program_code VARCHAR(20) UNIQUE NOT NULL`, `program_name VARCHAR(120) NOT NULL`, `faculty_id INT NOT NULL FK -> faculties`, `total_credits_required INT NOT NULL CHECK (total_credits_required > 0)`.
- **`courses`**: `course_id VARCHAR(10) PK`, `course_name VARCHAR(120) NOT NULL`, `faculty_id INT NOT NULL FK -> faculties`, `credits SMALLINT NOT NULL CHECK (credits > 0)`, `midterm_weight NUMERIC(3,2) NOT NULL DEFAULT 0.40 CHECK (midterm_weight >= 0 AND midterm_weight <= 1)`, `final_weight NUMERIC(3,2) NOT NULL DEFAULT 0.60 CHECK (final_weight >= 0 AND final_weight <= 1)`, `CONSTRAINT chk_course_weights CHECK (midterm_weight + final_weight = 1.00)`.
- **`curricula`**: `program_id INT FK -> programs ON DELETE CASCADE`, `course_id VARCHAR(10) FK -> courses ON DELETE CASCADE`, `recommended_term SMALLINT NOT NULL CHECK (recommended_term > 0)`, `is_mandatory BOOLEAN NOT NULL DEFAULT TRUE`, `PK (program_id, course_id)`.
- **`course_prerequisites`**: `course_id VARCHAR(10) FK -> courses ON DELETE CASCADE`, `prereq_course_id VARCHAR(10) FK -> courses ON DELETE CASCADE`, `PK (course_id, prereq_course_id)`, `CONSTRAINT chk_no_self_prereq CHECK (course_id <> prereq_course_id)`.

### 3.3 Scheduling
- **`semesters`**: `semester_id VARCHAR(6) PK`, `semester_name VARCHAR(50) NOT NULL`, `start_date DATE NOT NULL`, `end_date DATE NOT NULL`, `reg_start TIMESTAMP NOT NULL`, `reg_end TIMESTAMP NOT NULL`, `tuition_per_credit BIGINT NOT NULL CHECK (tuition_per_credit > 0)`, `is_current BOOLEAN NOT NULL DEFAULT FALSE`, `CHECK (end_date > start_date)`, `CHECK (reg_end > reg_start)`.
- **`rooms`**: `room_id VARCHAR(15) PK`, `building VARCHAR(30) NOT NULL`, `capacity INT NOT NULL CHECK (capacity > 0)`.
- **`class_sections`**: `section_id SERIAL PK`, `section_code VARCHAR(20) UNIQUE NOT NULL`, `course_id VARCHAR(10) NOT NULL FK -> courses`, `semester_id VARCHAR(6) NOT NULL FK -> semesters`, `lecturer_id VARCHAR(10) FK -> lecturers`, `room_id VARCHAR(15) FK -> rooms`, `max_capacity INT NOT NULL CHECK (max_capacity > 0)`, `min_capacity INT NOT NULL DEFAULT 5 CHECK (min_capacity >= 0)`, `status VARCHAR(20) NOT NULL DEFAULT 'OPEN' CHECK (status IN ('PROPOSED','OPEN','CLOSED','CANCELLED'))`, `created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `CHECK (min_capacity <= max_capacity)`.
- **`schedules`**: `schedule_id SERIAL PK`, `section_id INT NOT NULL FK -> class_sections ON DELETE CASCADE`, `day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7)`, `start_period SMALLINT NOT NULL CHECK (start_period BETWEEN 1 AND 12)`, `end_period SMALLINT NOT NULL CHECK (end_period BETWEEN 1 AND 12)`, `CONSTRAINT uq_schedule_section_slot UNIQUE (section_id, day_of_week, start_period)`, `CHECK (end_period >= start_period)`.

### 3.4 Transactions & Audit (Strict 3NF)
- **`registrations`**: `registration_id SERIAL PK`, `student_id VARCHAR(10) NOT NULL FK -> students`, `section_id INT NOT NULL FK -> class_sections` (`course_id` and `semester_id` normalized out via `section_id` to eliminate 3NF transitive dependency), `status VARCHAR(20) NOT NULL DEFAULT 'REGISTERED' CHECK (status IN ('REGISTERED','DROPPED','CANCELLED'))`, `registered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`.
  - Partial Unique Index: `uq_reg_student_section_active ON registrations(student_id, section_id) WHERE status = 'REGISTERED'`.
  - Trigger: `trg_reg_no_dup_course` (`fn_check_duplicate_course_reg`) prevents registering two sections of the same course in the same semester.
- **`grades`**: `grade_id SERIAL PK`, `registration_id INT UNIQUE NOT NULL FK -> registrations ON DELETE CASCADE`, `midterm_score NUMERIC(4,2) CHECK (midterm_score BETWEEN 0 AND 10)`, `final_score NUMERIC(4,2) CHECK (final_score BETWEEN 0 AND 10)`, `midterm_weight NUMERIC(3,2) NOT NULL CHECK (midterm_weight >= 0 AND midterm_weight <= 1)`, `final_weight NUMERIC(3,2) NOT NULL CHECK (final_weight >= 0 AND final_weight <= 1)`, `total_score NUMERIC(4,2) CHECK (total_score BETWEEN 0 AND 10)`, `letter_grade VARCHAR(2)`, `grade_point NUMERIC(3,2) CHECK (grade_point BETWEEN 0 AND 4)`, `status VARCHAR(20) NOT NULL DEFAULT 'DRAFT' CHECK (status IN ('DRAFT','SUBMITTED','LOCKED'))`, `locked_by INT FK -> user_accounts`, `locked_at TIMESTAMP`, `updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `CONSTRAINT chk_grade_weights CHECK (midterm_weight + final_weight = 1.00)`.
- **`tuitions`**: `tuition_id SERIAL PK`, `student_id VARCHAR(10) NOT NULL FK -> students`, `semester_id VARCHAR(6) NOT NULL FK -> semesters`, `total_credits INT NOT NULL DEFAULT 0 CHECK (total_credits >= 0)`, `rate_per_credit BIGINT NOT NULL CHECK (rate_per_credit > 0)`, `total_amount BIGINT NOT NULL DEFAULT 0 CHECK (total_amount >= 0)`, `paid_amount BIGINT NOT NULL DEFAULT 0 CHECK (paid_amount >= 0)`, `status VARCHAR(20) NOT NULL DEFAULT 'UNPAID' CHECK (status IN ('UNPAID','PARTIAL','PAID'))`, `updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `UNIQUE (student_id, semester_id)`.
- **`payments`**: `payment_id SERIAL PK`, `tuition_id INT NOT NULL FK -> tuitions`, `amount BIGINT NOT NULL CHECK (amount > 0)`, `payment_method VARCHAR(30) NOT NULL DEFAULT 'BANK_TRANSFER' CHECK (payment_method IN ('CASH','BANK_TRANSFER','ONLINE'))`, `paid_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`, `recorded_by INT FK -> user_accounts`, `note TEXT`.
- **`audit_logs`**: `log_id SERIAL PK`, `table_name VARCHAR(50) NOT NULL`, `action VARCHAR(20) NOT NULL`, `record_id VARCHAR(50) NOT NULL`, `actor_user_id INT`, `detail TEXT`, `created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP`.

---

## 4. Views, Triggers & Stored Functions (`sql/02_views_triggers.sql`)

### Views
- `vw_open_sections`: Open class sections joined with `courses`, `lecturers`, `user_accounts`, `rooms`, enrolled count, remaining slots, and aggregated weekly schedule text (owner-invoker so `app_user` and `db_student` see accurate open-section occupancy without exposing peer enrollments).
- `vw_student_timetable` (`WITH (security_invoker = true)`): Active (`REGISTERED`) sections and weekly schedule slots filtered by RLS per student and semester.
- `vw_student_transcript` (`WITH (security_invoker = true)`): Student grades joined with `registrations`, `class_sections`, and `courses` (RLS-scoped to own student or lecturer's assigned sections).
- `vw_student_gpa` (`WITH (security_invoker = true)`): Per-student, per-semester GPA, credits taken, and credits passed (from `LOCKED` grades, RLS-scoped).
- `vw_student_cpa` (`WITH (security_invoker = true)`): Per-student cumulative CPA (best attempt per course), accumulated credits, and failed credit debt (RLS-scoped).
- `vw_tuition_debt` (`WITH (security_invoker = true)`): Tuition invoice rows with computed `remaining_debt = total_amount - paid_amount` and student full name (RLS-scoped).
- `vw_grade_distribution`: Aggregated counts of `A+`, `A`, `B+`, `B`, `C+`, `C`, `D+`, `D`, `F` and average `total_score` per `(semester_id, course_id)`.

### Triggers, Stored Functions & Stored Procedures
- `fn_check_section_capacity()` → `trg_section_capacity_check` (`BEFORE INSERT OR UPDATE` on `class_sections`): enforces `max_capacity <= rooms.capacity` (BR-05).
- `fn_check_schedule_conflict()` → `trg_schedule_conflict_check` (`BEFORE INSERT OR UPDATE` on `schedules`): enforces no room or lecturer overlap in same semester (BR-04).
- `fn_check_section_assign_conflict()` → `trg_section_assign_conflict_check` (`BEFORE UPDATE OF room_id, lecturer_id, status` on `class_sections`): re-validates schedule conflicts when re-assigning room/lecturer (BR-04).
- `fn_check_duplicate_course_reg()` (`SECURITY DEFINER`) → `trg_reg_no_dup_course` (`BEFORE INSERT OR UPDATE` on `registrations`): enforces BR-01 (no duplicate active course registration in same semester) under strict 3NF and RLS.
- `fn_grade_calc_and_lock()` → `trg_grade_calc_and_lock` (`BEFORE INSERT OR UPDATE OR DELETE` on `grades`): blocks editing/deleting `LOCKED` grades unless `current_setting('app.allow_locked_grade_edit', true) = 'true'` (BR-11); auto-defaults weights from `courses` when NULL; auto-computes `total_score`, `letter_grade`, `grade_point` (BR-10).
- `fn_touch_updated_at()` → `trg_touch_*` (`BEFORE UPDATE` on `class_sections`, `registrations`, `grades`, `tuitions`).
- `fn_audit_row()` (`SECURITY DEFINER`) → `trg_audit_registrations`, `trg_audit_grades`, `trg_audit_payments`, `trg_audit_user_accounts`, `trg_audit_class_sections` (`AFTER INSERT OR UPDATE OR DELETE`): appends immutable audit rows to `audit_logs` reading `app.current_user_id` without exposing direct `INSERT` on `audit_logs` (BR-16).
- `fn_recalculate_tuition(p_student_id VARCHAR, p_semester_id VARCHAR)` (`SECURITY DEFINER`): recomputes and upserts `tuitions` from active registered credits and `semesters.tuition_per_credit`, enforcing own-student check when called by `db_student` (BR-13, BR-17).
- `fn_authenticate_user(p_username VARCHAR, p_password_hash VARCHAR)` (`SECURITY DEFINER`): authenticates active accounts via `app_user` without granting `app_user` `SELECT` on `user_accounts` (BR-16).
- `fn_section_enrolled_count(p_section_id INT)` (`SECURITY DEFINER`): returns active registration count for capacity validation under RLS (BR-05, BR-17).
- `fn_demo_scale_summary()`, `fn_demo_top_cpa(INT)`, `fn_demo_grade_distribution(VARCHAR)`, `fn_demo_tuition_overview(VARCHAR)` (`SECURITY DEFINER`): read-only aggregate presentation showcase functions callable by `app_user` (US-18, BR-16).
- `fn_evaluate_academic_warnings(p_semester_id VARCHAR)`: updates `students.academic_status` and `students.max_credits_allowed` from failed credit debt (BR-12).
- `sp_cancel_under_enrolled_sections(p_semester_id VARCHAR)` (Procedure — `CALL`): cancels `OPEN` sections below `min_capacity`, cancels their registrations, and recalculates tuition (BR-08).
- `sp_lock_section_grades(p_section_id INT, p_approver_user_id INT)` (Procedure — `CALL`): verifies completeness and locks all active grades in a section (BR-11).
- `sp_record_tuition_payment(p_tuition_id INT, p_amount BIGINT, p_method VARCHAR, p_recorded_by INT, p_note TEXT)` (Procedure — `CALL`): locks tuition row `FOR UPDATE`, validates non-overpayment, inserts payment, and updates invoice status (BR-14).

---

## 5. Indexing Strategy (`sql/03_indexes.sql`)

| Index Name | Table & Columns | Type / Predicate | Purpose (HUST Week 8) |
|---|---|---|---|
| `uq_reg_student_section_active` | `registrations(student_id, section_id)` | Partial Unique (`WHERE status = 'REGISTERED'`) | Prevents duplicate active registration for same section |
| `idx_sections_sem_status` | `class_sections(semester_id, status, section_id)` | Composite B-Tree | Accelerates paged open-section browsing (Leftmost Prefix) |
| `idx_sections_open_course` | `class_sections(course_id, semester_id)` | Partial B-Tree (`WHERE status = 'OPEN'`) | Fast lookup of open sections per course |
| `idx_sections_lecturer` | `class_sections(lecturer_id, semester_id)` | Composite B-Tree (FK) | Fast lecturer teaching schedule & conflict check |
| `idx_sections_room` | `class_sections(room_id, semester_id)` | Composite B-Tree (FK) | Fast room conflict checks |
| `idx_schedules_section` | `schedules(section_id, day_of_week, start_period)` | Composite B-Tree (FK) | Fast timetable joins & overlap queries |
| `idx_reg_section_active` | `registrations(section_id)` | Partial B-Tree (`WHERE status = 'REGISTERED'`) | Fast `COUNT(*)` inside `FOR UPDATE` registration transaction (reduces lock hold time — Week 9 Lab 3) |
| `idx_reg_student_status` | `registrations(student_id, status, section_id)` | Composite B-Tree (FK) | Fast student timetable, credit count, and tuition calc |
| `idx_courses_name_pattern` | `courses(course_name text_pattern_ops)` | B-Tree Pattern Ops | Prefix `LIKE` course search under non-C collations |
| `idx_tuitions_sem_status` | `tuitions(semester_id, status)` | Composite B-Tree | Fast Finance debt filtering & reporting |
| `idx_payments_tuition` | `payments(tuition_id, paid_at DESC)` | Composite B-Tree (FK) | Fast student payment receipt history |
| `idx_audit_table_time` | `audit_logs(table_name, created_at DESC)` | Composite B-Tree | Fast Admin audit log filtering & paging |
