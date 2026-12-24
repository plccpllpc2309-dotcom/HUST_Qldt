# DATABASE FINAL PROJECT REPORT

**Topic**: Academic Management Database System (HUST QLDT — Academic Management System)
**DBMS**: PostgreSQL (`academic_mgmt`) — Demo Application: Java JDBC Terminal
**Group 7**:
- Bui Duc Son — 202417193
- Pham Duc Gia Bao — 202417101
- Pham Le Cong — 202417102

---

## PART 1. PROBLEM DESCRIPTION AND REAL-WORLD BUSINESS PROCESSES

### 1.1. Context and Objectives

At large universities such as Hanoi University of Science and Technology (the QLDT system), each semester involves thousands of students, hundreds of lecturers, and thousands of credit-based class sections. Managing these separately with spreadsheets easily leads to teaching schedule conflicts, overcrowded classrooms, over-enrollment due to concurrent race conditions, grade conversion errors, or missed prerequisites and tuition debts.

The objective of this project is to build a **normalized relational database (3NF) on PostgreSQL** combined with a **Java JDBC Terminal application** to manage the end-to-end academic lifecycle of students: from curriculum setup, class opening, concurrency-safe credit registration, grading and grade locking, GPA/CPA calculation & academic warnings, to tuition management – payments and system audit logging.

### 1.2. Six Core Business Processes

1. **Academic Setup & Class Opening (`Academic Setup`)**: Academic Affairs creates the semester (`20261`), configures registration time windows, and sets tuition per credit. Faculties/Institutes update curricula (`IT-E7`, `IT-1`, `IT-2`), prerequisites, propose class sections, assign lecturers and rooms, and assign class periods so that lecturer/room schedules do not overlap and section capacity does not exceed room capacity.
2. **Course Registration (`Course Registration`)**: During the registration window, students browse open sections and register online. The system simultaneously checks 5 conditions within a single transaction using row-level locking `SELECT ... FOR UPDATE`:
  - The student has no outstanding tuition debt from previous semesters (`total_amount > paid_amount`).
  - No duplicate registration for the same course in the same semester.
  - All prerequisite courses have been passed (`LOCKED` and grade not equal to `F`).
  - The schedule of the desired section does not overlap in day/period with already registered sections in the same semester.
  - Total credits in the semester do not exceed `max_credits_allowed` (24 credits normal; 18/14/12 if on academic warning) and actual enrollment is `< max_capacity`.
  - At the end of registration, Academic Affairs runs the procedure `sp_cancel_under_enrolled_sections` to cancel sections below minimum enrollment (`min_capacity`) and automatically recalculate tuition for affected students.
3. **Teaching, Grading & Grade Locking (`Teaching & Assessment`)**: Lecturers view teaching schedules and class rosters (`vw_student_transcript`), enter midterm and final scores (weight sum `midterm_weight + final_weight = 1.00`), and submit for approval (`SUBMITTED`). Triggers automatically compute the 10-point total score (rounded to 1 decimal place), convert to letter grade (`A+`, `A`, `B+`, `B`, `C+`, `C`, `D+`, `D`, `F`) and 4.0 scale. Academic Affairs approves and locks grades (`sp_lock_section_grades`); once `LOCKED`, lecturers cannot update or delete them unless authorized by Academic Affairs (`app.allow_locked_grade_edit = 'true'`).
4. **Academic Results & Warnings (`Academic Results & Warnings`)**: The system calculates semester GPA (`vw_student_gpa`) and cumulative CPA using the highest grade per course (`vw_student_cpa`). The function `fn_evaluate_academic_warnings` evaluates total failed credits (locked `F` grades): `<= 8` (`ACTIVE`, 24 cr), `9..16` (`WARNING_1`, 18 cr), `17..24` (`WARNING_2`, 14 cr), `> 24` (`WARNING_3`, 12 cr).
5. **Tuition & Payment Management (`Tuition & Payment`)**: Tuition is calculated automatically (`fn_recalculate_tuition`) as total valid registered credits multiplied by `tuition_per_credit`. Finance records payment receipts via the procedure `sp_record_tuition_payment` (which prevents overpaying beyond remaining debt). Students with unpaid debt for a semester are blocked from viewing that semester's grades and from registering for the next semester.
6. **System Administration & Audit Logging (`Administration & Audit`)**: Administrators manage accounts, roles, and query the `audit_logs` table populated automatically by triggers on every change to `registrations`, `grades`, `payments`, `user_accounts`, and `class_sections`.

### 1.3. Real-World Scenarios and Sample Form

- **Scenario 1 — Last-Seat Contention (`Race Condition`)**: Class section `152001` (`section_id = 101`, course `IT3292`) in semester `20261` has `max_capacity = 3` with 2 students already enrolled (`202410001` and `202417193`). Two students `sv_bao` (`202417101`) and `sv_cong` (`202417102`) submit registration simultaneously in two parallel terminals. Thanks to row locking `SELECT ... FROM class_sections WHERE section_id = 101 FOR UPDATE OF cs`, the first session takes the 3rd seat (`3/3`), while the second waits for commit, then re-reads `enrolled = 3 >= 3` and receives `"Class section is full"` without overflowing capacity.
- **Scenario 2 — Tuition Debt & Prerequisite Blocking**: Student `sv_an` (`202410001`) owes 4,500,000 VND for semester `20251` (6 credits × 750,000 VND), having paid only 1,500,000 VND (`PARTIAL`, 3,000,000 VND remaining), so they are blocked from viewing `20251` grades and registering for `20261` until Finance collects the balance. Student `sv_binh` (`202410002`) failed 10 credits in `20251`, so academic warning evaluation moves them to `WARNING_1` (18-credit limit) and blocks registration for `IT3292` due to missing prerequisite `IT1110`.
- **Sample Form — Class Section Information & Academic Record**:

| **Field** | **Sample Actual Data in Database (`academic_mgmt`)** |
| --- | --- |
| Section Code / Course ID / Name | `152001` (`section_id=101`) / `IT3292` / `Database Systems` (3 credits) |
| Lecturer / Room / Schedule | `GV001` (`Nguyen Van Cuong`) / `B1-301` (capacity 60) / Monday, Periods 1–3 |
| Sample Grade Conversion (`sv_son`, `IT1110`) | Midterm `8.5` (×0.4) + Final `9.0` (×0.6) = `8.8` → Letter `A` → 4.0 scale: `4.00` (`LOCKED`) |
| Sample Tuition Debt (`sv_an`, `20251`) | Credits: `6` \\| Unit Price: `750,000 VND` \\| Total Due: `4,500,000 VND` \\| Paid: `1,500,000 VND` \\| Remaining: `3,000,000 VND` (`PARTIAL`) |

---

## PART 2. USER ROLES AND FUNCTIONS

| **User Group (`role_name`)** | **Sample Accounts (PW: `123456`)** | **Main Functions in System & Java Terminal** |
| --- | --- | --- |
| **1. Student (`STUDENT`)** | `sv_son`, `sv_bao`, `sv_cong`, `sv_an`, `sv_binh`, `sv_chi`..`sv_oanh` (15 sample accounts) | View personal profile & academic status; view curriculum; search/paginate open sections; register/drop courses (5-rule check + `FOR UPDATE`); view timetable; view grades & GPA/CPA (blocked if tuition unpaid); view tuition debt & payment receipt history (isolated to own rows via PostgreSQL RLS on `db_student`). |
| **2. Lecturer (`LECTURER`)** | `gv001`..`gv007` (7 sample accounts) | View teaching schedule by semester; view class rosters; enter/edit midterm and final scores for unlocked grades; submit grade sheets (`DRAFT` → `SUBMITTED`, restricted to own sections via RLS on `db_lecturer`). |
| **3. Academic Affairs (`ACADEMIC_AFFAIRS`)** | `academic` | Full academic control: CRUD courses & prerequisites; create semesters & adjust registration windows; open sections, assign lecturers/rooms/schedules (trigger checks conflict/capacity); cancel under-enrolled sections (`sp_cancel_under_enrolled_sections`); approve & lock grades (`LOCKED`) or authorized unlock; run academic warning evaluation (`fn_evaluate_academic_warnings`); view grade distribution statistics (`vw_grade_distribution`). |
| **4. Faculty Staff (`FACULTY_STAFF`)** | `faculty` | Search/create courses, manage prerequisites, propose/open class sections, update lecturer/room/schedule assignments, and view grade distribution reports (blocked from grade locking, semester opening, section cancellation, and academic warnings reserved for Academic Affairs). |
| **5. Finance (`FINANCE`)** | `finance` | Configure tuition per credit per semester; bulk-recalculate semester tuition; filter unpaid/partial debt lists (`vw_tuition_debt`); record payments safely against overpayment (`FOR UPDATE` / `sp_record_tuition_payment`); export collection and debt summary reports by semester. |
| **6. Administrator (`ADMIN`)** | `admin` | View roles & accounts; create new accounts (SHA-256 hashed); activate/deactivate accounts; change user roles; query system audit logs (`audit_logs`) with pagination and table filtering. |

---

## PART 3. DATABASE DESIGN

### 3.1. Entity – Relationship Diagram (ERD)

![18-table 3NF ERD Diagram (DBeaver)](../sql/ERD.png)

```mermaid
erDiagram
    roles ||--o{ user_accounts : "assigns_role"
    user_accounts ||--o| students : "student_profile"
    user_accounts ||--o| lecturers : "lecturer_profile"
    faculties ||--o{ programs : "manages"
    faculties ||--o{ lecturers : "works_at"
    faculties ||--o{ courses : "offers"
    programs ||--o{ students : "enrolls_in"
    programs ||--o{ curricula : "curriculum"
    courses ||--o{ curricula : "in_curriculum"
    courses ||--o{ course_prerequisites : "course"
    courses ||--o{ course_prerequisites : "prerequisite"
    courses ||--o{ class_sections : "opens_section"
    semesters ||--o{ class_sections : "hosts"
    lecturers ||--o{ class_sections : "teaches"
    rooms ||--o{ class_sections : "assigned_room"
    class_sections ||--o{ schedules : "has_schedule"
    students ||--o{ registrations : "registers"
    class_sections ||--o{ registrations : "receives"
    registrations ||--o| grades : "has_grade"
    students ||--o{ tuitions : "tuition_invoice"
    semesters ||--o{ tuitions : "term_tuition"
    tuitions ||--o{ payments : "has_payment"
```

### 3.2. List of 18 Tables, Primary Keys, Foreign Keys, and 3NF Constraints

The `academic_mgmt` database consists of **18 tables** (meeting the ≥ 8 table requirement with no transitive functional dependencies — `registrations` stores only `student_id` and `section_id`, deriving `course_id` and `semester_id` via `class_sections`):

| **No.** | **Table Name** | **Primary Key (PK)** | **Foreign Key (FK)** | **Key Integrity Constraints** |
| --- | --- | --- | --- | --- |
| 1 | `roles` | `role_id` | *(No FK — root lookup)* | `role_name UNIQUE NOT NULL` |
| 2 | `user_accounts` | `user_id` | `role_id → roles` | `username UNIQUE`, `email UNIQUE`, `is_active DEFAULT TRUE` |
| 3 | `faculties` | `faculty_id` | *(No FK — root lookup)* | `faculty_code UNIQUE NOT NULL`, `faculty_name NOT NULL` |
| 4 | `programs` | `program_id` | `faculty_id → faculties` | `program_code UNIQUE`, `CHECK (total_credits_required > 0)` |
| 5 | `students` | `student_id` | `user_id → user_accounts`, `program_id → programs` | `user_id UNIQUE`, `CHECK (gender IN ('M','F'))`, `CHECK (academic_status IN (...))`, `DEFAULT 24`, `CHECK (max_credits_allowed > 0)` |
| 6 | `lecturers` | `lecturer_id` | `user_id → user_accounts`, `faculty_id → faculties` | `user_id UNIQUE NOT NULL` |
| 7 | `courses` | `course_id` | `faculty_id → faculties` | `CHECK (credits > 0)`, `DEFAULT 0.40/0.60`, `CHECK (midterm_weight + final_weight = 1.00)` |
| 8 | `curricula` | `(program_id, course_id)` | `program_id → programs`, `course_id → courses` | `CHECK (recommended_term > 0)`, `is_mandatory DEFAULT TRUE` |
| 9 | `course_prerequisites` | `(course_id, prereq_course_id)` | `course_id → courses`, `prereq_course_id → courses` | `CHECK (course_id <> prereq_course_id)` |
| 10 | `semesters` | `semester_id` | *(No FK — root lookup)* | `CHECK (end_date > start_date)`, `CHECK (reg_end > reg_start)`, `CHECK (tuition_per_credit > 0)`, `is_current DEFAULT FALSE` |
| 11 | `rooms` | `room_id` | *(No FK — root lookup)* | `CHECK (capacity > 0)`, `building NOT NULL` |
| 12 | `class_sections` | `section_id` | `course_id → courses`, `semester_id → semesters`, `lecturer_id → lecturers`, `room_id → rooms` | `section_code UNIQUE`, `CHECK (max_capacity > 0)`, `CHECK (min_capacity <= max_capacity)`, `status DEFAULT 'OPEN'` |
| 13 | `schedules` | `schedule_id` | `section_id → class_sections` (`ON DELETE CASCADE`) | `UNIQUE (section_id, day_of_week, start_period)`, `CHECK (day_of_week BETWEEN 1 AND 7)`, `CHECK (end_period >= start_period)` |
| 14 | `registrations` | `registration_id` | `student_id → students`, `section_id → class_sections` | Partial Unique `uq_reg_student_section_active`, `status DEFAULT 'REGISTERED'`, Trigger blocks duplicate course in same term |
| 15 | `grades` | `grade_id` | `registration_id → registrations`, `locked_by → user_accounts` | `registration_id UNIQUE`, `CHECK (midterm_score BETWEEN 0 AND 10)`, `CHECK (midterm_weight + final_weight = 1.00)`, Trigger computes & locks grades |
| 16 | `tuitions` | `tuition_id` | `student_id → students`, `semester_id → semesters` | `UNIQUE (student_id, semester_id)`, `CHECK (total_amount >= 0)`, `CHECK (paid_amount >= 0)`, `status DEFAULT 'UNPAID'` |
| 17 | `payments` | `payment_id` | `tuition_id → tuitions`, `recorded_by → user_accounts` | `CHECK (amount > 0)`, `CHECK (payment_method IN ('CASH','BANK_TRANSFER','ONLINE'))`, `paid_at DEFAULT CURRENT_TIMESTAMP` |
| 18 | `audit_logs` | `log_id` | *(No FK — immutable log)* | `created_at DEFAULT CURRENT_TIMESTAMP`, auto-populated by 5 `trg_audit_*` triggers |

### 3.3. Data Scale and Security Mechanisms

- **Data Scale (`04_seed_data.sql`)**: Generated using `setseed(0.42)` + `generate_series`, totaling **180 students** (`15` sample + `165` bulk), **20 lecturers** (`7` sample + `13` bulk), **24 courses**, **5 semesters** (`20241`, `20242`, `20251`, `20252`, `20261`), **109 class sections**, **1,637 registrations**, **1,637 grade records**, **833 tuition invoices**, **1,381 payment receipts**, and **5,355 audit log rows** — far exceeding the 1,000-row minimum for main tables.
- **Security, Role-Based Access & Row-Level Security (`05_roles_security.sql`)**: The bootstrap account `app_user` follows least privilege (read-only public lookups and `SECURITY DEFINER` functions such as `fn_authenticate_user`, `fn_demo_*`; direct queries on `students`, `user_accounts`, `grades`, `tuitions`, `payments`, `audit_logs` fail immediately with `SQLState 42501`). After login, Java switches to the role-specific PostgreSQL account (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`), combined with column-level privileges (hiding `user_accounts.password_hash`) and **Row-Level Security (`CREATE POLICY`)** on 6 sensitive tables to isolate student/lecturer data. All Java queries use parameterized `PreparedStatement` (`?`).

---

## PART 4. TEAM TASK ASSIGNMENT TABLE

| **Member (ID)** | **Database Module & Report Responsibility** | **Java Code / Spec-Kit Responsibility** | **Individual Queries (20 Queries)** |
| --- | --- | --- | --- |
| **Bui Duc Son** (`202417193`) | Design `01_schema.sql` (Academics & Scheduling: `faculties`, `courses`, `curricula`, `course_prerequisites`, `rooms`, `class_sections`, `schedules`); schedule/capacity triggers; Report Parts 1 & 3; slide consolidation. | `AcademicDao.java`, `Course.java`, `ClassSection.java`, Spec `spec.md` & `data-model.md`. | **20 queries (`202417193_bui_duc_son.sql`)**: 10 Basic (7 SELECT + 3 DML) + 10 Advanced covering 10 techniques (Backup `rooms`). |
| **Pham Duc Gia Bao** (`202417101`) | Design `02_views_triggers.sql` (`programs`, `students`, `lecturers`, `registrations`, `grades`); GPA/CPA views, academic warning function, grade-locking procedure; data seeding `04_seed_data.sql`. | `RegistrationDao.java`, `GradeDao.java`, `GradeRecord.java`, `FOR UPDATE` transaction demo. | **20 queries (`202417101_pham_duc_gia_bao.sql`)**: 10 Basic (7 SELECT + 3 DML) + 10 Advanced covering 10 techniques (Backup `faculties`). |
| **Pham Le Cong** (`202417102`) | Design `03_indexes.sql`, `05_roles_security.sql`, `06_demo_reset.sql`, `07_roles_reset.sql` (`semesters`, `tuitions`, `payments`, `roles`, `user_accounts`, `audit_logs`); audit triggers; Project Summary Sheet. | `Db.java`, `AuthDao.java`, `FinanceDao.java`, `AdminDao.java`, `DemoDao.java`, `App.java`, `traceability-matrix.md`. | **20 queries (`202417102_pham_le_cong.sql`)**: 10 Basic (7 SELECT + 3 DML) + 10 Advanced covering 10 techniques (Backup `semesters`). |

---

## PART 5. LIST OF 20 INDIVIDUAL QUERIES PER STUDENT

*(Submission note: Execute each query sequentially in pgAdmin/DBeaver or `psql`, capture a clear screenshot of the result to insert directly below each query, and record a verification video running all 20 queries for each member.)*

### 5.1. Bui Duc Son — Student ID: 202417193 (Courses, Curricula, Sections & Schedules)

#### Query 1 — `Basic (SELECT)`

- **Requirement**: List all courses with 3 or more credits along with their managing faculty/institute name, sorted by credits descending and course ID ascending.

```sql
SELECT c.course_id, c.course_name, c.credits, c.midterm_weight, c.final_weight, f.faculty_name
FROM   courses c
JOIN   faculties f ON f.faculty_id = c.faculty_id
WHERE  c.credits >= 3
ORDER  BY c.credits DESC, c.course_id ASC;
```

![Query 1](PhotoAndVideo/BuiDucSon/Photo/1.png)

#### Query 2 — `Basic (SELECT)`

- **Requirement**: Display the Global ICT program curriculum including recommended term, course ID, course name, credits, and mandatory/elective flag.

```sql
SELECT cu.recommended_term, c.course_id, c.course_name, c.credits, cu.is_mandatory
FROM   curricula cu
JOIN   programs p ON p.program_id = cu.program_id
JOIN   courses c  ON c.course_id  = cu.course_id
WHERE  p.program_code = 'IT-E7'
ORDER  BY cu.recommended_term, c.course_id;
```

![Query 2](PhotoAndVideo/BuiDucSon/Photo/2.png)

#### Query 3 — `Basic (SELECT)`

- **Requirement**: List courses that have prerequisite requirements, showing both the course name and its prerequisite course name.

```sql
SELECT cp.course_id, c1.course_name AS course_name, cp.prereq_course_id, c2.course_name AS prereq_course_name
FROM   course_prerequisites cp
JOIN   courses c1 ON c1.course_id = cp.course_id
JOIN   courses c2 ON c2.course_id = cp.prereq_course_id
ORDER  BY cp.course_id, cp.prereq_course_id;
```

![Query 3](PhotoAndVideo/BuiDucSon/Photo/3.png)

#### Query 4 — `Basic (SELECT)`

- **Requirement**: Summarize the number of rooms, total capacity, and maximum capacity per building, ordered by total capacity descending.

```sql
SELECT building, COUNT(*) AS room_count, SUM(capacity) AS total_capacity, MAX(capacity) AS max_capacity
FROM   rooms
GROUP  BY building
ORDER  BY total_capacity DESC;
```

![Query 4](PhotoAndVideo/BuiDucSon/Photo/4.png)

#### Query 5 — `Basic (SELECT)`

- **Requirement**: Count the number of class sections and total capacity grouped by semester and section status.

```sql
SELECT cs.semester_id, cs.status, COUNT(*) AS section_count, SUM(cs.max_capacity) AS total_capacity
FROM   class_sections cs
GROUP  BY cs.semester_id, cs.status
ORDER  BY cs.semester_id DESC, cs.status;
```

![Query 5](PhotoAndVideo/BuiDucSon/Photo/5.png)

#### Query 6 — `Basic (SELECT)`

- **Requirement**: List rooms used by 3 or more class sections across the entire system.

```sql
SELECT r.room_id, r.building, r.capacity, COUNT(cs.section_id) AS section_count
FROM   rooms r
JOIN   class_sections cs ON cs.room_id = r.room_id
GROUP  BY r.room_id, r.building, r.capacity
HAVING COUNT(cs.section_id) >= 3
ORDER  BY section_count DESC, r.room_id;
```

![Query 6](PhotoAndVideo/BuiDucSon/Photo/6.png)

#### Query 7 — `Basic (SELECT)`

- **Requirement**: View the detailed timetable of open sections in semester 20261 including section code, course ID, day, periods, room, and assigned lecturer.

```sql
SELECT cs.section_id, cs.section_code, cs.course_id, c.course_name,
       sc.day_of_week, sc.start_period, sc.end_period, cs.room_id, u.full_name AS lecturer_name
FROM   class_sections cs
JOIN   courses c          ON c.course_id   = cs.course_id
JOIN   schedules sc       ON sc.section_id = cs.section_id
LEFT JOIN lecturers l     ON l.lecturer_id = cs.lecturer_id
LEFT JOIN user_accounts u ON u.user_id     = l.user_id
WHERE  cs.semester_id = '20261'
  AND  cs.status = 'OPEN'
ORDER  BY sc.day_of_week, sc.start_period, cs.section_id;
```

![Query 7](PhotoAndVideo/BuiDucSon/Photo/7.png)

#### Query 8 — `Basic (INSERT)`

- **Requirement**: Insert a test course with ID IT9991, 3 credits, 40% midterm weight, and 60% final weight.

```sql
INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight)
VALUES ('IT9991', 'Cloud Foundations', 1, 3, 0.40, 0.60);
```

![Query 8](PhotoAndVideo/BuiDucSon/Photo/8.png)

#### Query 9 — `Basic (UPDATE)`

- **Requirement**: Update test course IT9991 to 4 credits and change weights to 30% midterm and 70% final.

```sql
UPDATE courses
SET    credits = 4, midterm_weight = 0.30, final_weight = 0.70
WHERE  course_id = 'IT9991';
```

![Query 9](PhotoAndVideo/BuiDucSon/Photo/9.png)

#### Query 10 — `Basic (DELETE)`

- **Requirement**: Delete the test course IT9991 to preserve the baseline dataset.

```sql
DELETE FROM courses
WHERE  course_id = 'IT9991';
```

![Query 10](PhotoAndVideo/BuiDucSon/Photo/10.png)

#### Query 11 — `Advanced - Subquery [Group A]`

- **Requirement**: Find all rooms with capacity greater than the average room capacity in the system.

```sql
SELECT room_id, building, capacity
FROM   rooms
WHERE  capacity > (SELECT AVG(capacity) FROM rooms)
ORDER  BY capacity DESC, room_id;
```

![Query 11](PhotoAndVideo/BuiDucSon/Photo/11.png)

#### Query 12 — `Advanced - CTE (WITH) [Group A]`

- **Requirement**: Calculate current enrollment per open section in semester 20261 and filter sections with available seats along with their fill rate.

```sql
WITH section_fill AS (
    SELECT cs.section_id, cs.section_code, cs.course_id, cs.max_capacity,
           COUNT(r.registration_id) AS enrolled
    FROM   class_sections cs
    LEFT JOIN registrations r
           ON r.section_id = cs.section_id
          AND r.status = 'REGISTERED'
    WHERE  cs.semester_id = '20261' AND cs.status = 'OPEN'
    GROUP  BY cs.section_id, cs.section_code, cs.course_id, cs.max_capacity
)
SELECT section_id, section_code, course_id, enrolled, max_capacity,
       (max_capacity - enrolled) AS available_slots,
       ROUND(enrolled * 100.0 / max_capacity, 1) AS fill_rate_pct
FROM   section_fill
WHERE  enrolled < max_capacity
ORDER  BY fill_rate_pct DESC, section_id;
```

![Query 12](PhotoAndVideo/BuiDucSon/Photo/12.png)

#### Query 13 — `Advanced - View [Group A]`

- **Requirement**: Create a view summarizing the number of courses and total mandatory/elective credits per program, then query it.

```sql
DROP VIEW IF EXISTS vw_son_curriculum_summary;
CREATE OR REPLACE VIEW vw_son_curriculum_summary AS
SELECT p.program_code, p.program_name,
       cu.is_mandatory,
       COUNT(cu.course_id) AS course_count,
       SUM(c.credits) AS total_credits
FROM   programs p
JOIN   curricula cu ON cu.program_id = p.program_id
JOIN   courses c    ON c.course_id   = cu.course_id
GROUP  BY p.program_code, p.program_name, cu.is_mandatory;

SELECT * FROM vw_son_curriculum_summary ORDER BY program_code, is_mandatory DESC;
```

![Query 13](PhotoAndVideo/BuiDucSon/Photo/13.png)

#### Query 14 — `Advanced - Index [Group A]`

- **Requirement**: Create an index to optimize schedule lookups by day and periods, verify the index definition, and inspect the execution plan.

```sql
DROP INDEX IF EXISTS idx_son_schedules_day_period;
CREATE INDEX idx_son_schedules_day_period
    ON schedules (day_of_week, start_period, end_period);

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'schedules' AND indexname = 'idx_son_schedules_day_period';

EXPLAIN ANALYZE
SELECT section_id, day_of_week, start_period, end_period
FROM   schedules
WHERE  day_of_week = 1 AND start_period BETWEEN 1 AND 3;
```

![Query 14 (Image 1/2)](PhotoAndVideo/BuiDucSon/Photo/14-1.png)

![Query 14 (Image 2/2)](PhotoAndVideo/BuiDucSon/Photo/14-2.png)

#### Query 15 — `Advanced - Function [Group B]`

- **Requirement**: Write a function taking a course ID and semester ID to return the count of open sections, then test it.

```sql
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

SELECT fn_son_count_open_sections_by_course('IT3292', '20261') AS open_it3292_sections;
```

![Query 15](PhotoAndVideo/BuiDucSon/Photo/15.png)

#### Query 16 — `Advanced - Procedure [Group B]`

- **Requirement**: Write a procedure to update the maximum capacity of a class section with validation, test it, and restore the original value.

```sql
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
```

![Query 16 (Image 1/2)](PhotoAndVideo/BuiDucSon/Photo/16.png)

![Query 16 (Image 2/2)](PhotoAndVideo/BuiDucSon/Photo/16-2.png)

#### Query 17 — `Advanced - Trigger [Group B]`

- **Requirement**: Create a trigger preventing direct bidirectional prerequisite cycles between two courses and demonstrate it firing.

```sql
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
```

![Query 17](PhotoAndVideo/BuiDucSon/Photo/17.png)

#### Query 18 — `Advanced - Transaction [Group B]`

- **Requirement**: Execute a committed transaction inserting a temporary room (`BEGIN`/`COMMIT`), then a second transaction updating its capacity with a `SAVEPOINT`, `ROLLBACK TO SAVEPOINT`, and full `ROLLBACK`, and finally delete the test room to preserve the baseline dataset.

```sql
BEGIN;
INSERT INTO rooms (room_id, building, capacity) VALUES ('C7-999', 'C7', 35);
COMMIT;
SELECT room_id, building, capacity FROM rooms WHERE room_id = 'C7-999';

BEGIN;
UPDATE rooms SET capacity = 50 WHERE room_id = 'C7-999';
SAVEPOINT after_update_room;
UPDATE rooms SET capacity = 60 WHERE room_id = 'C7-999';
ROLLBACK TO SAVEPOINT after_update_room;
SELECT room_id, building, capacity FROM rooms WHERE room_id = 'C7-999';
ROLLBACK;

SELECT room_id, building, capacity FROM rooms WHERE room_id = 'C7-999';
DELETE FROM rooms WHERE room_id = 'C7-999';
```

![Query 18 (Image 1/3)](PhotoAndVideo/BuiDucSon/Photo/18-1.png)

![Query 18 (Image 2/3)](PhotoAndVideo/BuiDucSon/Photo/18-2.png)

![Query 18 (Image 3/3)](PhotoAndVideo/BuiDucSon/Photo/18-3.png)

#### Query 19 — `Advanced - Role/Permission [Group B]`

- **Requirement**: Create a scheduler role, grant SELECT on courses and rooms, grant SELECT/INSERT/UPDATE on schedules, revoke INSERT on schedules, and verify privileges.

```sql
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
```

![Query 19](PhotoAndVideo/BuiDucSon/Photo/19-1.png)

#### Query 20 — `Advanced - Backup/Restore [Group B]`

- **Requirement**: Back up the `rooms` lookup table (no foreign keys) to a file, restore it into a test database, and verify row counts.

```sql
-- Terminal commands (PowerShell / cmd):
--   pg_dump -U postgres -t rooms -f rooms_backup.sql academic_mgmt
--   psql -U postgres -d kiemtra -f rooms_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS rooms_restored FROM rooms;"
SELECT COUNT(*) AS rooms_source_count FROM rooms;
```

![Query 20 (Image 1/2)](PhotoAndVideo/BuiDucSon/Photo/20-1.png)

![Query 20 (Image 2/2)](PhotoAndVideo/BuiDucSon/Photo/20-2.png)

### 5.2. Pham Duc Gia Bao — Student ID: 202417101 (Students, Lecturers, Registrations & Grades)

#### Query 1 — `Basic (SELECT)`

- **Requirement**: List all K69 cohort students in the Global ICT program with student ID, full name, date of birth, gender, and academic status.

```sql
SELECT s.student_id, u.full_name, s.dob, s.gender, s.academic_status, p.program_code
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
WHERE  s.cohort = 'K69'
  AND  p.program_code = 'IT-E7'
ORDER  BY s.student_id;
```

![Query 1](PhotoAndVideo/PhamDucGiaBao/Photo/query_01.png)

#### Query 2 — `Basic (SELECT)`

- **Requirement**: Count the number of students enrolled in each training program and cohort.

```sql
SELECT p.program_code, p.program_name, s.cohort, COUNT(*) AS student_count
FROM   students s
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY p.program_code, p.program_name, s.cohort
ORDER  BY p.program_code, s.cohort;
```

![Query 2](PhotoAndVideo/PhamDucGiaBao/Photo/query_02.png)

#### Query 3 — `Basic (SELECT)`

- **Requirement**: List active course registrations in semester 20261 along with student full name, section code, and course ID.

```sql
SELECT r.registration_id, r.student_id, u.full_name, cs.section_code, cs.course_id, r.registered_at
FROM   registrations r
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
JOIN   class_sections cs ON cs.section_id = r.section_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
ORDER  BY r.registration_id
LIMIT  30;
```

![Query 3](PhotoAndVideo/PhamDucGiaBao/Photo/query_03.png)

#### Query 4 — `Basic (SELECT)`

- **Requirement**: Compute the average, highest, and lowest 10-point total scores per course for locked grades in semester 20241.

```sql
SELECT cs.course_id, c.course_name,
       COUNT(*) AS graded_students,
       ROUND(AVG(g.total_score), 2) AS avg_score,
       MAX(g.total_score) AS max_score,
       MIN(g.total_score) AS min_score
FROM   grades g
JOIN   registrations r   ON r.registration_id = g.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   courses c         ON c.course_id       = cs.course_id
WHERE  cs.semester_id = '20241'
  AND  g.status = 'LOCKED'
GROUP  BY cs.course_id, c.course_name
ORDER  BY avg_score DESC;
```

![Query 4](PhotoAndVideo/PhamDucGiaBao/Photo/query_04.png)

#### Query 5 — `Basic (SELECT)`

- **Requirement**: List all lecturers assigned to teach 2 or more class sections.

```sql
SELECT l.lecturer_id, u.full_name, l.title, f.faculty_code, COUNT(cs.section_id) AS teaching_sections
FROM   lecturers l
JOIN   user_accounts u   ON u.user_id    = l.user_id
JOIN   faculties f       ON f.faculty_id = l.faculty_id
JOIN   class_sections cs ON cs.lecturer_id = l.lecturer_id
GROUP  BY l.lecturer_id, u.full_name, l.title, f.faculty_code
HAVING COUNT(cs.section_id) >= 2
ORDER  BY teaching_sections DESC, l.lecturer_id;
```

![Query 5](PhotoAndVideo/PhamDucGiaBao/Photo/query_05.png)

#### Query 6 — `Basic (SELECT)`

- **Requirement**: Find the top 10 students with the highest total scores in course IT3292 across semesters with locked grades.

```sql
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
```

![Query 6](PhotoAndVideo/PhamDucGiaBao/Photo/query_06.png)

#### Query 7 — `Basic (SELECT)`

- **Requirement**: Summarize total registered credits per student in semester 20261, showing only students taking 3 or more credits.

```sql
SELECT r.student_id, u.full_name, SUM(c.credits) AS total_credits, COUNT(*) AS course_count
FROM   registrations r
JOIN   class_sections cs ON cs.section_id = r.section_id
JOIN   courses c         ON c.course_id   = cs.course_id
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
GROUP  BY r.student_id, u.full_name
HAVING SUM(c.credits) >= 3
ORDER  BY total_credits DESC, r.student_id
LIMIT  30;
```

![Query 7](PhotoAndVideo/PhamDucGiaBao/Photo/query_07.png)

#### Query 8 — `Basic (INSERT)`

- **Requirement**: Insert a test registration for student 202417102 into open section 106 (course IT3283) in semester 20261.

```sql
INSERT INTO registrations (student_id, section_id, status)
VALUES ('202417102', 106, 'REGISTERED');
```

![Query 8](PhotoAndVideo/PhamDucGiaBao/Photo/query_08.png)

#### Query 9 — `Basic (UPDATE)`

- **Requirement**: Update the test registration of student 202417102 in section 106 to DROPPED status.

```sql
UPDATE registrations
SET    status = 'DROPPED'
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'REGISTERED';
```

![Query 9](PhotoAndVideo/PhamDucGiaBao/Photo/query_09.png)

#### Query 10 — `Basic (DELETE)`

- **Requirement**: Delete the dropped test registration for student 202417102 in section 106 to preserve the baseline dataset.

```sql
DELETE FROM registrations
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'DROPPED';
```

![Query 10](PhotoAndVideo/PhamDucGiaBao/Photo/query_10.png)

#### Query 11 — `Advanced - Subquery [Group A]`

- **Requirement**: Find all students who have not registered for any class section in semester 20261.

```sql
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
```

![Query 11](PhotoAndVideo/PhamDucGiaBao/Photo/query_11.png)

#### Query 12 — `Advanced - CTE (WITH) [Group A]`

- **Requirement**: Compute each student's GPA for semester 20241 and list the top 15 students with GPA 3.20 or higher.

```sql
WITH gpa_20241 AS (
    SELECT r.student_id,
           SUM(c.credits) AS total_credits,
           ROUND(SUM(g.grade_point * c.credits) / SUM(c.credits), 2) AS gpa
    FROM   registrations r
    JOIN   class_sections cs ON cs.section_id     = r.section_id
    JOIN   courses c         ON c.course_id       = cs.course_id
    JOIN   grades g          ON g.registration_id = r.registration_id
    WHERE  cs.semester_id = '20241'
      AND  r.status = 'REGISTERED'
      AND  g.status = 'LOCKED'
      AND  g.grade_point IS NOT NULL
    GROUP  BY r.student_id
    HAVING SUM(c.credits) > 0
)
SELECT t.student_id, u.full_name, t.total_credits, t.gpa
FROM   gpa_20241 t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.gpa >= 3.20
ORDER  BY t.gpa DESC, t.student_id
LIMIT  15;
```

![Query 12](PhotoAndVideo/PhamDucGiaBao/Photo/query_12.png)

#### Query 13 — `Advanced - View [Group A]`

- **Requirement**: Create a view calculating total failed credits (locked F grades) per student, then query students with debt credits.

```sql
DROP VIEW IF EXISTS vw_bao_student_debt_credits;
CREATE OR REPLACE VIEW vw_bao_student_debt_credits AS
SELECT s.student_id,
       u.full_name,
       p.program_code,
       SUM(c.credits) AS failed_credits
FROM   students s
JOIN   user_accounts u   ON u.user_id         = s.user_id
JOIN   programs p        ON p.program_id      = s.program_id
JOIN   registrations r   ON r.student_id      = s.student_id
JOIN   grades g          ON g.registration_id = r.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   courses c         ON c.course_id       = cs.course_id
WHERE  r.status = 'REGISTERED'
  AND  g.status = 'LOCKED'
  AND  g.letter_grade = 'F'
GROUP  BY s.student_id, u.full_name, p.program_code;

SELECT * FROM vw_bao_student_debt_credits ORDER BY failed_credits DESC, student_id LIMIT 20;
```

![Query 13](PhotoAndVideo/PhamDucGiaBao/Photo/query_13.png)

#### Query 14 — `Advanced - Index [Group A]`

- **Requirement**: Create a partial index supporting letter grade statistics on locked grade records, verify the index, and inspect the execution plan.

```sql
DROP INDEX IF EXISTS idx_bao_grades_locked_letter;
CREATE INDEX idx_bao_grades_locked_letter
    ON grades (letter_grade)
    WHERE status = 'LOCKED';

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'grades' AND indexname = 'idx_bao_grades_locked_letter';

EXPLAIN ANALYZE
SELECT COUNT(*) FROM grades WHERE status = 'LOCKED' AND letter_grade = 'F';
```

![Query 14](PhotoAndVideo/PhamDucGiaBao/Photo/query_14.png)

#### Query 15 — `Advanced - Function [Group B]`

- **Requirement**: Write a function accepting a student ID and returning their current cumulative GPA (CPA), then test it.

```sql
CREATE OR REPLACE FUNCTION fn_bao_get_student_cpa(p_student_id VARCHAR)
RETURNS NUMERIC(3,2) AS $$
DECLARE
    v_cpa NUMERIC(3,2);
BEGIN
    SELECT cpa INTO v_cpa
    FROM   vw_student_cpa
    WHERE  student_id = p_student_id;
    IF v_cpa IS NULL THEN
        RETURN 0.00;
    END IF;
    RETURN v_cpa;
END;
$$ LANGUAGE plpgsql;

SELECT s.student_id, fn_bao_get_student_cpa(s.student_id) AS current_cpa
FROM   students s
WHERE  s.student_id IN ('202417193', '202417101', '202417102', '202410002')
ORDER  BY s.student_id;
```

![Query 15](PhotoAndVideo/PhamDucGiaBao/Photo/query_15.png)

#### Query 16 — `Advanced - Procedure [Group B]`

- **Requirement**: Write a procedure to update a student's credit limit within the range 12 to 28, test it, and restore the original value.

```sql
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
```

![Query 16](PhotoAndVideo/PhamDucGiaBao/Photo/query_16.png)

#### Query 17 — `Advanced - Trigger [Group B]`

- **Requirement**: Create a trigger blocking dismissed students from registering for new class sections and demonstrate it firing.

```sql
CREATE OR REPLACE FUNCTION fn_bao_check_student_active_reg()
RETURNS TRIGGER AS $$
DECLARE
    v_status VARCHAR(20);
BEGIN
    IF NEW.status = 'REGISTERED' THEN
        SELECT academic_status INTO v_status
        FROM   students
        WHERE  student_id = NEW.student_id;

        IF v_status = 'DISMISSED' THEN
            RAISE EXCEPTION 'Student % is DISMISSED and cannot register for classes', NEW.student_id;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_bao_prevent_dismissed_reg ON registrations;
CREATE TRIGGER trg_bao_prevent_dismissed_reg
BEFORE INSERT ON registrations
FOR EACH ROW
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
```

![Query 17](PhotoAndVideo/PhamDucGiaBao/Photo/query_17.png)

#### Query 18 — `Advanced - Transaction [Group B]`

- **Requirement**: Execute a committed transaction updating a draft final score (`BEGIN`/`COMMIT`), then a second transaction applying two updates with a `SAVEPOINT`, `ROLLBACK TO SAVEPOINT`, and full `ROLLBACK`, and finally restore `final_score = NULL` to preserve the baseline dataset.

```sql
BEGIN;
UPDATE grades SET final_score = 8.5 WHERE registration_id = 13;
COMMIT;
SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;

BEGIN;
UPDATE grades SET final_score = 9.0 WHERE registration_id = 13;
SAVEPOINT after_first_update;
UPDATE grades SET final_score = 7.5 WHERE registration_id = 13;
ROLLBACK TO SAVEPOINT after_first_update;
SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;
ROLLBACK;

SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;
UPDATE grades SET final_score = NULL WHERE registration_id = 13;
```

![Query 18](PhotoAndVideo/PhamDucGiaBao/Photo/query_18.png)

#### Query 19 — `Advanced - Role/Permission [Group B]`

- **Requirement**: Create a grader role, grant SELECT on transcript view and grades, grant column-level UPDATE on grade components, temporarily grant then revoke DELETE, and verify privileges.

```sql
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_bao_grader') THEN
        CREATE ROLE role_bao_grader;
    END IF;
END $$;

GRANT SELECT ON vw_student_transcript, grades TO role_bao_grader;
GRANT UPDATE (midterm_score, final_score, status) ON grades TO role_bao_grader;
GRANT DELETE ON grades TO role_bao_grader;
REVOKE DELETE ON grades FROM role_bao_grader;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_bao_grader'
ORDER  BY table_name, privilege_type;

SELECT grantee, table_name, column_name, privilege_type
FROM   information_schema.column_privileges
WHERE  grantee = 'role_bao_grader' AND table_name = 'grades'
ORDER  BY column_name, privilege_type;
```

![Query 19](PhotoAndVideo/PhamDucGiaBao/Photo/query_19.png)

#### Query 20 — `Advanced - Backup/Restore [Group B]`

- **Requirement**: Back up the `faculties` lookup table (no foreign keys) to a file, restore it into a test database, and verify row counts.

```sql
-- Terminal commands (PowerShell / cmd):
--   pg_dump -U postgres -t faculties -f faculties_backup.sql academic_mgmt
--   psql -U postgres -d kiemtra -f faculties_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS faculties_restored FROM faculties;"
SELECT COUNT(*) AS faculties_source_count FROM faculties;
```

![Query 20](PhotoAndVideo/PhamDucGiaBao/Photo/query_20.png)

### 5.3. Pham Le Cong — Student ID: 202417102 (Semesters, Tuition, Payments, Accounts & Audit)

#### Query 1 — `Basic (SELECT)`

- **Requirement**: List all unpaid or partial tuition invoices in semester 20251 with student full name and remaining debt, sorted by debt descending.

```sql
SELECT t.tuition_id, t.student_id, u.full_name, t.total_credits,
       t.total_amount, t.paid_amount, (t.total_amount - t.paid_amount) AS remaining_debt, t.status
FROM   tuitions t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.semester_id = '20251'
  AND  t.status IN ('UNPAID', 'PARTIAL')
ORDER  BY remaining_debt DESC, t.student_id;
```

![Query 1](PhotoAndVideo/PhamLeCong/Photo/query_1.png)

#### Query 2 — `Basic (SELECT)`

- **Requirement**: Summarize total tuition due, total paid, and total remaining debt per semester.

```sql
SELECT t.semester_id,
       COUNT(*) AS invoice_count,
       SUM(t.total_amount) AS total_billed,
       SUM(t.paid_amount)  AS total_paid,
       SUM(t.total_amount - t.paid_amount) AS total_debt
FROM   tuitions t
GROUP  BY t.semester_id
ORDER  BY t.semester_id DESC;
```

![Query 2](PhotoAndVideo/PhamLeCong/Photo/query_2.png)

#### Query 3 — `Basic (SELECT)`

- **Requirement**: Summarize transaction count, total amount, and average payment amount by payment method.

```sql
SELECT p.payment_method, COUNT(*) AS payment_count, SUM(p.amount) AS total_amount, ROUND(AVG(p.amount), 0) AS avg_payment
FROM   payments p
GROUP  BY p.payment_method
ORDER  BY total_amount DESC;
```

![Query 3](PhotoAndVideo/PhamLeCong/Photo/query_3.png)

#### Query 4 — `Basic (SELECT)`

- **Requirement**: List all semesters in the system along with tuition per credit and semester duration in days.

```sql
SELECT semester_id, semester_name, start_date, end_date,
       (end_date - start_date) AS duration_days,
       tuition_per_credit, is_current
FROM   semesters
ORDER  BY semester_id DESC;
```

![Query 4](PhotoAndVideo/PhamLeCong/Photo/query_4.png)

#### Query 5 — `Basic (SELECT)`

- **Requirement**: Count the number of active user accounts grouped by role.

```sql
SELECT r.role_name, COUNT(u.user_id) AS account_count
FROM   roles r
LEFT JOIN user_accounts u ON u.role_id = r.role_id AND u.is_active = TRUE
GROUP  BY r.role_name
ORDER  BY account_count DESC, r.role_name;
```

![Query 5](PhotoAndVideo/PhamLeCong/Photo/query_5.png)

#### Query 6 — `Basic (SELECT)`

- **Requirement**: Count audit log records by table name and action type, keeping only groups with 10 or more records.

```sql
SELECT table_name, action, COUNT(*) AS log_count
FROM   audit_logs
GROUP  BY table_name, action
HAVING COUNT(*) >= 10
ORDER  BY log_count DESC;
```

![Query 6](PhotoAndVideo/PhamLeCong/Photo/query_6.png)

#### Query 7 — `Basic (SELECT)`

- **Requirement**: Display the 20 largest tuition payment transactions along with student name, semester, and recording staff member.

```sql
SELECT p.payment_id, t.semester_id, t.student_id, u_sv.full_name AS student_name,
       p.amount, p.payment_method, p.paid_at, u_staff.full_name AS recorded_by_name
FROM   payments p
JOIN   tuitions t            ON t.tuition_id = p.tuition_id
JOIN   students s            ON s.student_id = t.student_id
JOIN   user_accounts u_sv    ON u_sv.user_id = s.user_id
LEFT JOIN user_accounts u_staff ON u_staff.user_id = p.recorded_by
ORDER  BY p.amount DESC, p.payment_id DESC
LIMIT  20;
```

![Query 7](PhotoAndVideo/PhamLeCong/Photo/query_7.png)

#### Query 8 — `Basic (INSERT)`

- **Requirement**: Insert a test account for a new finance staff member into `user_accounts`.

```sql
INSERT INTO user_accounts (username, password_hash, full_name, email, role_id, is_active)
VALUES ('staff_temp', '123456', 'Nguyen Van Tam', 'tam.nv@hust.edu.vn', 5, TRUE);
```

![Query 8](PhotoAndVideo/PhamLeCong/Photo/query_8.png)

#### Query 9 — `Basic (UPDATE)`

- **Requirement**: Temporarily deactivate the newly created test account by setting `is_active = FALSE`.

```sql
UPDATE user_accounts
SET    is_active = FALSE
WHERE  username = 'staff_temp';
```

![Query 9](PhotoAndVideo/PhamLeCong/Photo/query_9.png)

#### Query 10 — `Basic (DELETE)`

- **Requirement**: Delete the test account to preserve the baseline dataset.

```sql
DELETE FROM user_accounts
WHERE  username = 'staff_temp';
```

![Query 10](PhotoAndVideo/PhamLeCong/Photo/query_10.png)

#### Query 11 — `Advanced - Subquery [Group A]`

- **Requirement**: Find tuition invoices in semester 20241 whose total amount due exceeds the average invoice amount for that semester.

```sql
SELECT t.tuition_id, t.student_id, t.semester_id, t.total_credits, t.total_amount, t.status
FROM   tuitions t
WHERE  t.semester_id = '20241'
  AND  t.total_amount > (
      SELECT AVG(total_amount)
      FROM   tuitions
      WHERE  semester_id = '20241'
  )
ORDER  BY t.total_amount DESC, t.student_id
LIMIT  20;
```

![Query 11](PhotoAndVideo/PhamLeCong/Photo/query_11.png)

#### Query 12 — `Advanced - CTE (WITH) [Group A]`

- **Requirement**: Aggregate cumulative tuition debt across all semesters per student and list students with remaining balance.

```sql
WITH debt_by_student AS (
    SELECT t.student_id,
           SUM(t.total_amount) AS billed,
           SUM(t.paid_amount)  AS paid,
           SUM(t.total_amount - t.paid_amount) AS remaining_debt
    FROM   tuitions t
    GROUP  BY t.student_id
)
SELECT d.student_id, u.full_name, d.billed, d.paid, d.remaining_debt
FROM   debt_by_student d
JOIN   students s      ON s.student_id = d.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  d.remaining_debt > 0
ORDER  BY d.remaining_debt DESC, d.student_id
LIMIT  20;
```

![Query 12](PhotoAndVideo/PhamLeCong/Photo/query_12.png)

#### Query 13 — `Advanced - View [Group A]`

- **Requirement**: Create a view summarizing total tuition collected and remaining debt by program and semester, then query it.

```sql
CREATE OR REPLACE VIEW vw_cong_finance_by_program AS
SELECT t.semester_id,
       p.program_code,
       p.program_name,
       COUNT(*) AS student_count,
       SUM(t.total_amount) AS total_billed,
       SUM(t.paid_amount)  AS total_paid,
       SUM(t.total_amount - t.paid_amount) AS total_debt
FROM   tuitions t
JOIN   students s ON s.student_id = t.student_id
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY t.semester_id, p.program_code, p.program_name;

SELECT * FROM vw_cong_finance_by_program WHERE semester_id = '20241' ORDER BY program_code;
```

![Query 13](PhotoAndVideo/PhamLeCong/Photo/query_13.png)

#### Query 14 — `Advanced - Index [Group A]`

- **Requirement**: Create a partial index to speed up lookups of unpaid/partial tuition invoices by semester and student, verify it, and inspect the execution plan.

```sql
DROP INDEX IF EXISTS idx_cong_tuitions_unpaid;
CREATE INDEX idx_cong_tuitions_unpaid
    ON tuitions (semester_id, student_id)
    WHERE status IN ('UNPAID', 'PARTIAL');

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'tuitions' AND indexname = 'idx_cong_tuitions_unpaid';

EXPLAIN ANALYZE
SELECT tuition_id, student_id, total_amount, paid_amount
FROM   tuitions
WHERE  status IN ('UNPAID', 'PARTIAL') AND semester_id = '20261';
```

![Query 14 (Image 1/2)](PhotoAndVideo/PhamLeCong/Photo/query_14.png)

![Query 14 (Image 2/2)](PhotoAndVideo/PhamLeCong/Photo/query_14_1.png)

#### Query 15 — `Advanced - Function [Group B]`

- **Requirement**: Write a function accepting a student ID and returning total unpaid tuition debt across all semesters, then test it.

```sql
CREATE OR REPLACE FUNCTION fn_cong_student_total_debt(p_student_id VARCHAR)
RETURNS BIGINT AS $$
DECLARE
    v_debt BIGINT;
BEGIN
    SELECT SUM(total_amount - paid_amount) INTO v_debt
    FROM   tuitions
    WHERE  student_id = p_student_id;
    IF v_debt IS NULL THEN
        RETURN 0;
    END IF;
    RETURN v_debt;
END;
$$ LANGUAGE plpgsql;

SELECT student_id, fn_cong_student_total_debt(student_id) AS total_debt_vnd
FROM   students
WHERE  student_id IN ('202417193', '202410001')
ORDER  BY student_id;
```

![Query 15](PhotoAndVideo/PhamLeCong/Photo/query_15.png)

#### Query 16 — `Advanced - Procedure [Group B]`

- **Requirement**: Write a procedure to extend a semester's end date by a given number of days, execute it to verify, then restore the original value.

```sql
CREATE OR REPLACE PROCEDURE sp_cong_extend_semester_end(
    p_semester_id VARCHAR,
    p_extra_days  INT
)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE semesters
    SET    end_date = end_date + p_extra_days
    WHERE  semester_id = p_semester_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Semester % not found', p_semester_id;
    END IF;
END;
$$;

CALL sp_cong_extend_semester_end('20261', 7);
SELECT semester_id, start_date, end_date FROM semesters WHERE semester_id = '20261';
CALL sp_cong_extend_semester_end('20261', -7);
```

![Query 16 (Image 1/2)](PhotoAndVideo/PhamLeCong/Photo/query_16_1.png)

![Query 16 (Image 2/2)](PhotoAndVideo/PhamLeCong/Photo/query_16_2.png)

#### Query 17 — `Advanced - Trigger [Group B]`

- **Requirement**: Create a trigger preventing payment records from exceeding remaining tuition debt and demonstrate it firing.

```sql
CREATE OR REPLACE FUNCTION fn_cong_check_payment_not_overpay()
RETURNS TRIGGER AS $$
DECLARE
    v_total BIGINT;
    v_paid  BIGINT;
BEGIN
    SELECT total_amount, paid_amount
    INTO   v_total, v_paid
    FROM   tuitions
    WHERE  tuition_id = NEW.tuition_id;

    IF v_total IS NOT NULL AND (v_paid + NEW.amount) > v_total THEN
        RAISE EXCEPTION 'Payment (%) exceeds remaining debt (%) for tuition_id=%',
            NEW.amount, (v_total - v_paid), NEW.tuition_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_cong_check_payment_limit ON payments;
CREATE TRIGGER trg_cong_check_payment_limit
BEFORE INSERT ON payments
FOR EACH ROW EXECUTE FUNCTION fn_cong_check_payment_not_overpay();

DO $$
DECLARE
    v_tid INT;
BEGIN
    SELECT tuition_id INTO v_tid
    FROM   tuitions
    WHERE  student_id = '202410001' AND semester_id = '20251';

    INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
    VALUES (v_tid, 99999999, 'CASH', 4, 'Test overpay');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Trigger fired as expected: %', SQLERRM;
END $$;
```

![Query 17](PhotoAndVideo/PhamLeCong/Photo/query_17.png)

#### Query 18 — `Advanced - Transaction [Group B]`

- **Requirement**: Execute a committed transaction inserting a test payment (`BEGIN`/`COMMIT`), then a second transaction updating its note with a `SAVEPOINT`, `ROLLBACK TO SAVEPOINT`, and full `ROLLBACK`, and finally delete the test payment to preserve the baseline dataset.

```sql
BEGIN;
INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, 500000, 'CASH', 4, 'Test commit'
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';
COMMIT;
SELECT payment_id, amount, note FROM payments WHERE note = 'Test commit';

BEGIN;
UPDATE payments SET note = 'Test savepoint' WHERE note = 'Test commit';
SAVEPOINT after_update_payment;
UPDATE payments SET note = 'Aborted update' WHERE note = 'Test savepoint';
ROLLBACK TO SAVEPOINT after_update_payment;
SELECT payment_id, amount, note FROM payments WHERE note = 'Test savepoint';
ROLLBACK;

SELECT payment_id, amount, note FROM payments WHERE note = 'Test commit';
DELETE FROM payments WHERE note = 'Test commit';
```

![Query 18 (Image 1/7)](PhotoAndVideo/PhamLeCong/Photo/query_18.png)

![Query 18 (Image 2/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_1.png)

![Query 18 (Image 3/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_2.png)

![Query 18 (Image 4/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_3.png)

![Query 18 (Image 5/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_4.png)

![Query 18 (Image 6/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_5.png)

![Query 18 (Image 7/7)](PhotoAndVideo/PhamLeCong/Photo/query_18_6.png)

#### Query 19 — `Advanced - Role/Permission [Group B]`

- **Requirement**: Create a cashier role, grant SELECT on tuitions/semesters, grant SELECT/INSERT on payments, temporarily grant then revoke SELECT on audit logs, and verify privileges.

```sql
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_cong_cashier') THEN
        CREATE ROLE role_cong_cashier;
    END IF;
END $$;

GRANT SELECT ON tuitions, semesters, audit_logs TO role_cong_cashier;
GRANT SELECT, INSERT ON payments TO role_cong_cashier;
REVOKE SELECT ON audit_logs FROM role_cong_cashier;

SELECT grantee, table_name, privilege_type
FROM   information_schema.role_table_grants
WHERE  grantee = 'role_cong_cashier'
ORDER  BY table_name, privilege_type;
```

![Query 19](PhotoAndVideo/PhamLeCong/Photo/query_19.png)

#### Query 20 — `Advanced - Backup/Restore [Group B]`

- **Requirement**: Back up the `semesters` lookup table (no foreign keys) to a file, restore it into a test database, and verify row counts.

```sql
-- Terminal commands (PowerShell / cmd):
--   pg_dump -U postgres -t semesters -f semesters_backup.sql academic_mgmt
--   psql -U postgres -d kiemtra -f semesters_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS semesters_restored FROM semesters;"
SELECT COUNT(*) AS semesters_source_count FROM semesters;
```

![Query 20 (Image 1/2)](PhotoAndVideo/PhamLeCong/Photo/query_20_1.png)

![Query 20 (Image 2/2)](PhotoAndVideo/PhamLeCong/Photo/query_20_2.png)

---

## APPENDIX: SCREENSHOT & VERIFICATION VIDEO TEMPLATE (PENDING)

All design, SQL, Java JDBC application, presentation slides, report content, and 75 individual query screenshots are ready for group review. Remaining items are tracked in the template below (see also `docs/PhotoAndVideo/README.md`):

| **Item** | **Path / Template Location** | **Status** |
| --- | --- | --- |
| 25 query screenshots — Bui Duc Son (`202417193`) | `docs/PhotoAndVideo/BuiDucSon/Photo/1.png` .. `20-2.png` (Section 5.1) | Ready |
| 20 query screenshots — Pham Duc Gia Bao (`202417101`) | `docs/PhotoAndVideo/PhamDucGiaBao/Photo/query_01.png` .. `query_20.png` (Section 5.2) | Ready |
| 29 query screenshots — Pham Le Cong (`202417102`) | `docs/PhotoAndVideo/PhamLeCong/Photo/query_1.png` .. `query_20_2.png` (Section 5.3) | Ready |
| Individual 20-query videos (3 members) | Submitted outside Git (`*.mp4` added to `.gitignore`): `202417193.mp4`, `202417101.mp4`, `202417102.mp4` | Pending |
| Group Java JDBC Terminal demo video | Submitted outside Git (`*.mp4` added to `.gitignore`): `group_java_demo.mp4` | Pending |
| Final PDF export & Project Summary page count | Export report (`10--20` pages) and fill in `[...]` in `docs/Project_Summary_Sheet.md` | Pending |
