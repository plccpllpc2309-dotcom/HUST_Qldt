# Feature Specification: Academic Management System Database (HUST QLDT)

**Feature Branch**: `001-academic-management`
**Created**: 2026-12-13
**Status**: Approved (Core Demo Scope)
**Source Presentation**: `Database Lab 1st Presentation (3).pdf` (Bùi Đức Sơn - 202417193, Phạm Đức Gia Bảo - 202417101, Phạm Lê Công - 202417102)
**Reference System**: QLDT (Quản lý đào tạo) — Hanoi University of Science and Technology (HUST)
**Delivery Mode**: Plain Java JDBC Terminal Application + PostgreSQL 18 Database (no frontend)

---

## 1. Scope Overview

### 1.1 In Scope (Core Demo Scope)

This specification covers the **Core Demo Scope** of the Academic Management System derived from `Database Lab 1st Presentation (3).pdf` (Slides 3–16) and aligned with HUST Database Lab (Weeks 1–10):

1. **Authentication & Role-Based Routing** (Slides 4, 9, 13): Login via `user_accounts` and `roles`, session context binding (`app.current_user_id`), and role-scoped terminal menus.
2. **Academic Setup & Scheduling** (Slides 6, 11, 15): Manage courses, prerequisites, semesters (including registration periods and tuition rates), curricula, class sections, room/lecturer assignment, weekly schedules with conflict detection, and cancellation of under-enrolled classes.
3. **Course Registration & Concurrency Control** (Slides 6, 9, 14): Browse curriculum and open sections (paginated and searchable), register/drop sections inside ACID transactions using `SELECT ... FOR UPDATE` with retry on `40001`/`40P01`, and view personal timetable.
4. **Grading, Grade Locking & Academic Results** (Slides 6, 7, 9, 10, 11, 14): Lecturer teaching schedule & roster viewing, component grade entry (midterm/final with weights summing to 100%), automatic 10-scale → letter → 4.0-scale conversion, Academic Affairs grade approval & locking (with authorized unlock override), GPA/CPA calculation, academic warning evaluation, and grade distribution reports.
5. **Tuition & Payment Management** (Slides 7, 9, 12): Per-credit tuition rate configuration, automatic tuition calculation from registered credits, atomic payment recording with overpayment protection, debt tracking, finance reports, and unpaid-tuition restriction on registration and grade viewing.
6. **System Administration & Audit Logging** (Slides 4, 13): Account & role management without exposing `password_hash`, least-privilege PostgreSQL gateway (`app_user`) switching into per-role DB logins (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) with Row-Level Security (RLS) isolation, and `SECURITY DEFINER` trigger-driven `audit_logs`.
7. **Presentation Showcase & Interactive `psql`-Style SQL Console** (Rubric Criteria 2 & 3): Pre-built terminal showcase summaries (`DemoDao` calling `SECURITY DEFINER` summary functions), interactive `psql`-style SQL REPL (`SqlConsoleDao`) supporting arbitrary multi-line/dollar-quoted SQL, catalog inspection (`\d`, `\d <table>`, `\dt`, `\dv`, `\di`, `\df`, `\du`, `\dp`, `\l`), live execution of the 60 individual queries (`\run <son|bao|cong> [1..20]`), one-command seed/demo restore (`\restore`, `\reset`), and per-role DB connection switching to demonstrate `42501` blocks and RLS filtering.

### 1.2 Deferred / Out of Scope for Core Demo v1

The following items appear in the full presentation vision (Slides 6–13) and are explicitly deferred to future iterations so the terminal demo remains focused and verifiable:

- Student attendance tracking (Slide 6, 10)
- Exam room/date scheduling (Slide 4, 9, 11)
- Student grade review / certificate request workflows (Slide 6, 9)
- Graduation eligibility review, language certificate tracking, and decision issuance (Slide 7, 11)
- CSV/PDF roster export and physical OS-level `pg_dump` backup execution from Java (Slide 10, 13)

---

## 2. Actors & Permissions

Derived from Slides 4 and 9–13:

| Actor ID | Role Name (`roles.role_name`) | Primary Responsibilities in Core Demo | Slide Ref |
|---|---|---|---|
| ACT-01 | `STUDENT` | Log in, view profile/status, browse curriculum & open sections, register/drop sections, view timetable, view grades/GPA/CPA, view tuition & payments | Slides 4, 9 |
| ACT-02 | `LECTURER` | Log in, view teaching schedule & class rosters, enter/edit/submit component grades before lock | Slides 4, 10 |
| ACT-03 | `ACADEMIC_AFFAIRS` | Manage courses, prerequisites, semesters, registration windows, open/cancel sections, assign rooms/lecturers/schedules, approve/lock/unlock grades, run academic warning evaluation & grade distribution reports | Slides 4, 11 |
| ACT-04 | `FACULTY_STAFF` | Manage courses/prerequisites, browse curricula, propose/open class sections and assign lecturers (shares Academic menu with Academic Affairs; restricted from grade locking/unlocking and warning evaluation) | Slides 4, 6, 11 |
| ACT-05 | `FINANCE` | Configure per-credit tuition rates, recalculate semester tuition, record payments, view debt lists and financial collection reports | Slides 4, 12 |
| ACT-06 | `ADMIN` | Create accounts, activate/deactivate accounts, assign roles, inspect trigger-generated audit logs | Slides 4, 13 |

---

## 3. Business Rules Catalog

Every business rule is derived from `Database Lab 1st Presentation (3).pdf` and assigned an explicit enforcement layer (PostgreSQL Constraint, Trigger, Transaction Lock, or DAO Validation). Standard HUST QLDT numeric conventions are documented explicitly where the presentation states the rule qualitatively.

| Rule ID | Rule Statement | Enforcement Layer | Expected Failure Behavior / SQLState | Slide Ref |
|---|---|---|---|---|
| **BR-01** | **No duplicate course in the same semester**: A student cannot hold two active (`REGISTERED`) registrations for the same `course_id` within the same `semester_id`. | PostgreSQL trigger `trg_reg_no_dup_course` (`BEFORE INSERT OR UPDATE` checking `registrations JOIN class_sections`) + partial unique index `uq_reg_student_section_active` + pre-check in `RegistrationDao.registerClass` | Raises `P0001` or returns `"Already registered for course ... in semester ..."` | Slide 14 |
| **BR-02** | **Prerequisites must be satisfied**: Before registering for a course, the student must have passed (`letter_grade <> 'F'` and `total_score >= 4.0` with `status = 'LOCKED'`) every prerequisite in `course_prerequisites` for that course. | Checked inside `RegistrationDao.registerClass` transaction | Transaction rolled back; returns `"Missing prerequisite(s): ..."` | Slides 6, 14 |
| **BR-03** | **No student timetable overlap**: A student cannot register for a section whose weekly schedule slots (`day_of_week`, `start_period..end_period`) overlap with any of their existing `REGISTERED` sections in the same semester. | Checked inside `RegistrationDao.registerClass` transaction | Transaction rolled back; returns `"Timetable conflict with section ..."` | Slides 6, 14 |
| **BR-04** | **No lecturer or room timetable overlap**: A class section schedule cannot overlap on the same `semester_id`, `day_of_week`, and period range with another non-cancelled section sharing the same `room_id` or `lecturer_id`. | PostgreSQL triggers `trg_schedule_conflict_check` (on `schedules`) and `trg_section_assign_conflict_check` (on `class_sections`) | Raises PostgreSQL exception (`SQLState P0001`) rejecting conflicting assignment | Slides 6, 11, 14 |
| **BR-05** | **Class enrollment cannot exceed class capacity or room capacity**: (a) `class_sections.max_capacity <= rooms.capacity`; (b) active `REGISTERED` count must stay `<= max_capacity` even under concurrent registrations. | (a) Trigger `trg_section_capacity_check`; (b) Transaction in `RegistrationDao.registerClass` locks row via `SELECT ... FROM class_sections WHERE section_id = ? FOR UPDATE` before counting and inserting | (a) SQLState `P0001`; (b) Second concurrent session waits, sees updated count, rolls back, returns `"Class section is full"` | Slides 6, 14 (Week 9–10 Lab 3) |
| **BR-06** | **Registration period & section status check**: Students can only register or drop classes when the section is `OPEN` and `CURRENT_TIMESTAMP` is between `semesters.reg_start` and `semesters.reg_end`. | Checked inside `RegistrationDao.registerClass` and `RegistrationDao.dropClass` | Transaction rolled back; returns `"Registration period is closed"` or `"Class section is not OPEN"` | Slides 6, 11 |
| **BR-07** | **Semester credit limits**: Total credits of a student's `REGISTERED` sections in a semester cannot exceed `students.max_credits_allowed` (HUST standard: 24 credits normal, 18 on `WARNING_1`, 14 on `WARNING_2`, 12 on `WARNING_3`). | Checked inside `RegistrationDao.registerClass` transaction | Transaction rolled back; returns `"Credit limit exceeded (...)"` | Slides 6, 7 |
| **BR-08** | **Under-enrolled class cancellation**: Academic Affairs can cancel `OPEN` sections in a semester whose active enrollment count is strictly less than `min_capacity`; affected registrations become `CANCELLED` and student tuition is recalculated. | Transaction in `AcademicDao.cancelUnderEnrolledSections` calling `fn_recalculate_tuition` | Atomic commit across `class_sections`, `registrations`, and `tuitions` | Slides 6, 11 |
| **BR-09** | **Grade weights must sum to 100%**: `midterm_weight + final_weight = 1.00` (with each weight in `[0.00, 1.00]`) and component scores must be within `[0.0, 10.0]`. | PostgreSQL `CHECK` constraints on `courses` and `grades` (`midterm_weight + final_weight = 1.00`, `BETWEEN 0 AND 10`) | PostgreSQL `CHECK` violation (`SQLState 23514`) | Slide 14 |
| **BR-10** | **Automatic HUST grade conversion (10-scale → letter → 4.0-scale)**: When both `midterm_score` and `final_score` are present, `total_score = ROUND(midterm_score * midterm_weight + final_score * final_weight, 1)`, mapped via standard HUST scale: `>=9.5 → A+ (4.0)`, `>=8.5 → A (4.0)`, `>=8.0 → B+ (3.5)`, `>=7.0 → B (3.0)`, `>=6.5 → C+ (2.5)`, `>=5.5 → C (2.0)`, `>=5.0 → D+ (1.5)`, `>=4.0 → D (1.0)`, `<4.0 → F (0.0)`. | PostgreSQL trigger `trg_grade_calc_and_lock` (`BEFORE INSERT OR UPDATE` on `grades`) | Consistent derived columns regardless of entry path | Slide 6 |
| **BR-11** | **Locked grades cannot be modified without authorization**: Once a grade has `status = 'LOCKED'`, no lecturer or unauthorized query may modify or delete it. Only Academic Affairs may explicitly unlock a locked grade via an authorized transaction setting `SET LOCAL app.allow_locked_grade_edit = 'true'`. | PostgreSQL trigger `trg_grade_calc_and_lock` (`BEFORE UPDATE OR DELETE` on `grades`) + role check in `App`/`GradeDao` | Raises PostgreSQL exception (`SQLState P0001`: `"Locked grade cannot be modified without authorization"`) | Slides 6, 11, 14 |
| **BR-12** | **GPA, CPA, and Academic Warnings**: Semester GPA = credit-weighted average of 4.0-scale locked grades in that semester. CPA = credit-weighted average using the highest passed/latest attempt per course across all locked grades. Failed credit debt = sum of credits of courses whose best locked grade is `F`. Warning thresholds (HUST standard): `<=8 → ACTIVE (24 cr)`, `9..16 → WARNING_1 (18 cr)`, `17..24 → WARNING_2 (14 cr)`, `>24 → WARNING_3 (12 cr)`. | PostgreSQL views `vw_student_gpa`, `vw_student_cpa` + function `fn_evaluate_academic_warnings(semester_id)` | Deterministic update of `students.academic_status` and `students.max_credits_allowed` | Slide 7 |
| **BR-13** | **Automatic tuition calculation**: A student's tuition for a semester equals `(SUM of credits of REGISTERED sections in that semester) * semesters.tuition_per_credit` (in VND `BIGINT`). Status transitions automatically between `UNPAID`, `PARTIAL`, and `PAID`. | PostgreSQL function `fn_recalculate_tuition(student_id, semester_id)` invoked on registration, drop, section cancellation, or Finance batch recalculation | Keeps `tuitions` synchronized with registrations and rates | Slides 7, 12 |
| **BR-14** | **Payment integrity & overpayment prevention**: Payments must have `amount > 0` and cannot cause `paid_amount` to exceed `total_amount`. Concurrent payments on the same tuition row are serialized via `SELECT ... FOR UPDATE`. | `CHECK (amount > 0)` + transaction in `FinanceDao.recordPayment` with `FOR UPDATE` lock | Transaction rolled back; returns `"Payment exceeds remaining debt"` | Slides 7, 12 (Week 9) |
| **BR-15** | **Unpaid tuition restriction**: A student with unpaid tuition debt from any **prior** semester (`semester_id < target_semester_id` and `total_amount > paid_amount`) is blocked from registering for new classes; a student with unpaid tuition debt in a semester is blocked from viewing grades for that semester. | Checked in `RegistrationDao.registerClass` and `GradeDao.getStudentGrades` | Returns restriction message instructing student to settle tuition debt | Slide 7 |
| **BR-16** | **Security, Gateway Lockdown, SQL Injection Protection & Audit Trail**: (a) Pre-login gateway `app_user` is locked down to public catalog tables/views and `SECURITY DEFINER` auth/showcase functions (denying `SELECT * FROM students` / `user_accounts` / `grades` / `tuitions` / `payments` / `audit_logs` with `42501`); (b) after login via `fn_authenticate_user`, Java switches to the role's PostgreSQL account (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) and binds `app.current_user_id`, `app.current_student_id`, and `app.current_lecturer_id`; (c) all user inputs use `PreparedStatement` `?` placeholders; (d) `fn_audit_row()` (`SECURITY DEFINER`) appends immutable rows to `audit_logs`. | `02_views_triggers.sql` (`fn_authenticate_user`, `fn_audit_row`), `05_roles_security.sql` (`REVOKE` + per-role `GRANT`s), `Db.connectForRole`, `PreparedStatement` in all DAOs | Unauthorized table access raises `42501`; SQL injection neutralized; non-`db_admin` roles cannot read `audit_logs` or `user_accounts.password_hash` | Slides 4, 13 (Week 7, 9, 10) |
| **BR-17** | **Row-Level Security (RLS) & Column-Level Secret Protection**: (a) `ENABLE ROW LEVEL SECURITY` on `user_accounts`, `students`, `registrations`, `grades`, `tuitions`, and `payments` together with `WITH (security_invoker = true)` on sensitive student views restricts `db_student` to its own `app.current_student_id` rows and `db_lecturer` to grades of sections matching `app.current_lecturer_id`; (b) `user_accounts.password_hash` is never granted for `SELECT` to any application role. | `05_roles_security.sql` (`CREATE POLICY pol_*`, column-level `GRANT SELECT (...) ON user_accounts`), `02_views_triggers.sql` (`fn_section_enrolled_count`, `WITH (security_invoker = true)`) | Cross-student queries as `db_student` return 0 foreign rows; `SELECT * FROM user_accounts` raises `42501`; `SELECT fn_section_enrolled_count(...)` still reports accurate section fill without leaking peer rows | Slides 4, 13 (Week 9–10) |

---

## 4. User Stories & Acceptance Criteria

### Module A: Authentication & Session Control

#### US-01 — Role-Based Terminal Login (Priority: P1)
**As a** registered system user (Student, Lecturer, Academic Affairs, Faculty Staff, Finance, or Admin),
**I want to** log in with my username and password in the terminal,
**So that** I see only the menu and operations authorized for my role, and my database actions are attributed to my user ID in audit logs.
*(Slide ref: Slides 4, 9, 13)*

- **AC-01.1 (Valid login)**: Given an active account in `user_accounts` with matching SHA-256 password hash, when the user logs in, then the system binds `app.current_user_id` on the JDBC session and displays the menu matching `roles.role_name`.
- **AC-01.2 (Invalid credentials or inactive account)**: Given a wrong password, non-existent username, or `is_active = false`, when login is attempted, then the system rejects login without exposing whether the username exists and re-prompts.
- **AC-01.3 (SQL injection resilience)**: Given malicious input such as `' OR '1'='1` in username or password, when login is attempted via `PreparedStatement`, then authentication fails safely with 0 matched rows.

---

### Module B: Academic Setup & Scheduling

#### US-02 — Manage Courses & Prerequisites (Priority: P1)
**As an** Academic Affairs or Faculty Staff member,
**I want to** create/search courses and define prerequisite relationships between courses,
**So that** the course catalog and prerequisite graph are accurate before registration opens.
*(Slide ref: Slides 6, 11, 14, 15)*

- **AC-02.1 (Create valid course)**: Given valid `course_id`, `course_name`, `faculty_id`, `credits > 0`, and `midterm_weight + final_weight = 1.00`, when created, then the row is saved in `courses`.
- **AC-02.2 (Reject invalid grade weights — BR-09)**: Given `midterm_weight = 0.40` and `final_weight = 0.70`, when creating a course, then PostgreSQL rejects it with SQLState `23514`.
- **AC-02.3 (Define prerequisite)**: Given two distinct existing courses `(course_id, prereq_course_id)`, when added, then the prerequisite pair is saved; self-prerequisite (`course_id = prereq_course_id`) is rejected with `23514` and duplicates with `23505`.
- **AC-02.4 (Safe keyword search)**: Given a title keyword (including SQL metacharacters), when searching courses via `ILIKE ?`, then matching courses are returned safely with no SQL injection.

#### US-03 — Manage Semesters & Registration Windows (Priority: P1)
**As an** Academic Affairs officer,
**I want to** create semesters and update registration start/end windows and current semester flag,
**So that** class opening and student registration occur only within official timeframes.
*(Slide ref: Slides 6, 11)*

- **AC-03.1 (Create semester)**: Given valid `semester_id`, `start_date < end_date`, `reg_start < reg_end`, and `tuition_per_credit > 0`, when created, then the semester is stored.
- **AC-03.2 (Update registration window)**: Given an existing semester, when Academic Affairs updates `reg_start` and `reg_end` with `reg_end > reg_start`, then registration availability updates immediately.

#### US-04 — Open Class Sections, Assign Lecturers/Rooms & Schedule Without Conflicts (Priority: P1)
**As an** Academic Affairs or Faculty Staff member,
**I want to** open class sections, assign a lecturer and room, and add weekly schedule slots with automatic conflict and capacity validation,
**So that** no room is double-booked, no lecturer is double-scheduled, and class capacity never exceeds room capacity.
*(Slide ref: Slides 6, 11, 14)*

- **AC-04.1 (Open valid section)**: Given valid course, semester, lecturer, room, and `min_capacity <= max_capacity <= room.capacity`, when opened, then `class_sections` stores the section with `status = 'OPEN'`.
- **AC-04.2 (Reject capacity exceeding room — BR-05)**: Given `max_capacity > room.capacity`, when creating or updating a section, then `trg_section_capacity_check` raises `P0001` and aborts the write.
- **AC-04.3 (Detect room or lecturer conflict — BR-04)**: Given an existing `OPEN` section in the same semester using the same `room_id` OR same `lecturer_id` on overlapping `(day_of_week, start_period..end_period)`, when inserting a schedule slot, then `trg_schedule_conflict_check` raises `P0001` with conflict details.

#### US-05 — Cancel Under-Enrolled Class Sections (Priority: P2)
**As an** Academic Affairs officer,
**I want to** automatically cancel `OPEN` class sections whose enrollment is below `min_capacity`,
**So that** university resources are not wasted and affected students have their registrations cancelled and tuition recalculated.
*(Slide ref: Slides 6, 11)*

- **AC-05.1 (Atomic cancellation — BR-08)**: Given a semester containing an `OPEN` section with `enrolled_count < min_capacity`, when cancellation runs, then inside one transaction the section becomes `CANCELLED`, its active registrations become `CANCELLED`, and every affected student's tuition is recalculated.
- **AC-05.2 (Sufficiently enrolled sections untouched)**: Given an `OPEN` section with `enrolled_count >= min_capacity`, when cancellation runs, then that section remains `OPEN`.

---

### Module C: Course Registration & Timetable

#### US-06 — Browse Curriculum, Search & Paginate Open Class Sections (Priority: P1)
**As a** Student (or Staff),
**I want to** view my program's curriculum, search open sections by course keyword, and browse open sections with pagination and whitelisted sorting,
**So that** I can plan which classes to enroll in.
*(Slide ref: Slide 9; Week 10 Lab 2–3)*

- **AC-06.1 (View curriculum)**: Given a logged-in student, when viewing curriculum, then courses in their `program_id` are listed with recommended term, credits, mandatory flag, and prerequisites.
- **AC-06.2 (Paginated browse)**: Given page number `>= 1` and page size `> 0`, when listing open sections using `LIMIT ? OFFSET ?`, then sections with remaining capacity and schedule summary are displayed cleanly page by page; invalid page/pageSize throws `IllegalArgumentException`.

#### US-07 — Register for a Class Section Safely Under Concurrency (Priority: P1)
**As a** Student,
**I want to** register for an open class section with full business rule validation and safe concurrency control,
**So that** I am enrolled only when eligible and two students competing for the last seat can never overfill a class.
*(Slide ref: Slides 6, 9, 14; Week 9–10 Lab 3)*

- **AC-07.1 (Happy path)**: Given an active registration window, no prior unpaid tuition debt, satisfied prerequisites, no duplicate course in semester, no timetable overlap, credit limit not exceeded, and remaining capacity `>= 1`, when registering, then one `REGISTERED` row is created in `registrations`, an initial `DRAFT` row is created in `grades`, tuition is recalculated, and `audit_logs` records the registration.
- **AC-07.2 (Duplicate course rejected — BR-01)**: Given the student is already `REGISTERED` in another section of the same course in the same semester, when registering, then transaction rolls back and returns duplicate-course error.
- **AC-07.3 (Missing prerequisite rejected — BR-02)**: Given the student has not passed a required prerequisite course, when registering, then transaction rolls back and names the missing prerequisite.
- **AC-07.4 (Timetable overlap rejected — BR-03)**: Given the target section overlaps in day/period with an already registered section, when registering, then transaction rolls back and reports the conflicting section.
- **AC-07.5 (Credit limit exceeded — BR-07)**: Given `current_credits + course.credits > student.max_credits_allowed`, when registering, then transaction rolls back and reports the credit limit.
- **AC-07.6 (Unpaid prior tuition debt blocked — BR-15)**: Given the student has unpaid tuition in an earlier semester, when registering, then transaction rolls back and reports the tuition block.
- **AC-07.7 (Concurrent last-seat race condition prevented — BR-05)**: Given a section with `max_capacity = 3` and `2` existing registrations, when Terminal A and Terminal B simultaneously invoke `registerClass` (using optional pause before `INSERT`), then Terminal A locks the section row with `SELECT ... FOR UPDATE`, Terminal B blocks until Terminal A commits, and after A commits (`3/3`), Terminal B sees `count = 3 >= max_capacity = 3`, rolls back, and receives `"Class section is full"`. Final count is strictly `3`.
- **AC-07.8 (Retry on concurrency failure)**: Given SQLState `40001` or `40P01`, then the DAO retries the full transaction up to 3 times with backoff.

#### US-08 — Drop a Registered Class Section (Priority: P1)
**As a** Student,
**I want to** withdraw from a registered class section during the allowed registration period,
**So that** my seat is freed for other students and my semester tuition is recalculated.
*(Slide ref: Slides 6, 9)*

- **AC-08.1 (Drop within period — BR-06, BR-13)**: Given an active `REGISTERED` enrollment inside `reg_start..reg_end` with grade not `LOCKED`, when dropping, then registration status updates to `DROPPED`, tuition is recalculated, and the action is audited.
- **AC-08.2 (Drop outside period rejected — BR-06)**: Given current time outside `reg_start..reg_end`, when dropping, then transaction rolls back and returns `"Registration period is closed"`.

#### US-09 — View Student Timetable & Profile (Priority: P2)
**As a** Student,
**I want to** view my personal profile (program, academic status, credit limit) and weekly timetable for a semester,
**So that** I know my schedule and academic standing.
*(Slide ref: Slide 9)*

- **AC-09.1 (Timetable view)**: Given registered sections in a semester, when viewing timetable, then slots are displayed ordered by `day_of_week` and `start_period` with course, section code, room, and lecturer.

---

### Module D: Teaching, Grading & Academic Results

#### US-10 — View Teaching Schedule & Class Roster (Priority: P1)
**As a** Lecturer,
**I want to** view my assigned sections, weekly teaching schedule, and enrolled student roster,
**So that** I can manage my classes and know which students to grade.
*(Slide ref: Slide 10)*

- **AC-10.1 (Lecturer scoping)**: Given a logged-in lecturer, when viewing teaching schedule or roster, then only sections assigned to that `lecturer_id` are accessible.

#### US-11 — Enter, Edit & Submit Component Grades (Priority: P1)
**As a** Lecturer,
**I want to** enter or update midterm and final scores for students in my assigned class sections and submit the grade sheet,
**So that** the database automatically calculates final scores (10-scale, letter, 4.0-scale) for Academic Affairs approval.
*(Slide ref: Slides 6, 10, 14)*

- **AC-11.1 (Automatic calculation — BR-10)**: Given valid `midterm_score` and `final_score` in `[0, 10]` for a student in the lecturer's own section whose grade is not `LOCKED`, when saved, then `trg_grade_calc_and_lock` computes `total_score`, `letter_grade`, and `grade_point` automatically and `audit_logs` records the update.
- **AC-11.2 (Out-of-range score rejected — BR-09)**: Given a score `< 0` or `> 10`, when saved, then PostgreSQL raises `23514`.
- **AC-11.3 (Locked grade protected — BR-11)**: Given a grade with `status = 'LOCKED'`, when a lecturer attempts to update it, then `trg_grade_calc_and_lock` raises `P0001` and blocks the modification.
- **AC-11.4 (Submit section grades)**: Given all active students in the lecturer's section have midterm and final scores entered, when submitted, then their `DRAFT` grades transition to `SUBMITTED`.

#### US-12 — Approve, Lock & Authorized Unlock of Grades (Priority: P1)
**As an** Academic Affairs officer,
**I want to** approve and lock submitted section grades (and perform an audited authorized unlock if an official correction is required),
**So that** finalized grades cannot be tampered with.
*(Slide ref: Slides 6, 11, 14)*

- **AC-12.1 (Approve and lock)**: Given a section where active registrations have complete grades (`midterm_score` and `final_score` NOT NULL), when Academic Affairs approves & locks the section, then all active grades in the section become `LOCKED` with `locked_by` and `locked_at` populated inside one transaction, and audit logs are written.
- **AC-12.2 (Incomplete grade sheet rejected)**: Given a section with missing scores, when lock is attempted, then transaction rolls back and reports the number of ungraded students.
- **AC-12.3 (Authorized unlock — BR-11)**: Given a `LOCKED` grade, when Academic Affairs explicitly runs authorized unlock with a reason, then `SET LOCAL app.allow_locked_grade_edit = 'true'` allows transitioning `LOCKED → DRAFT` and writes an audit log entry.

#### US-13 — View Grades, GPA/CPA, Academic Warnings & Grade Distribution Reports (Priority: P1)
**As a** Student or Academic Affairs officer,
**I want to** view grades, semester GPA, cumulative CPA, evaluate academic warnings, and view grade distribution statistics,
**So that** academic progress and warning status are transparently tracked.
*(Slide ref: Slides 7, 9, 11)*

- **AC-13.1 (Student grade view with tuition restriction — BR-15)**: Given a student with `PAID` tuition for a semester (or `total_amount = 0`), when viewing grades, then all scores, letter grades, 4.0 points, semester GPA, and CPA are displayed; if tuition is `UNPAID` or `PARTIAL`, grade viewing for that semester is blocked with a debt message.
- **AC-13.2 (Warning evaluation — BR-12)**: When Academic Affairs runs `evaluateAcademicWarnings(semesterId)`, `fn_evaluate_academic_warnings` recomputes failed credit debt from locked grades and updates `students.academic_status` and `students.max_credits_allowed` accordingly.
- **AC-13.3 (Grade distribution report)**: When Academic Affairs queries grade distribution for a semester/course, `vw_grade_distribution` returns counts per letter grade (`A+`..`F`) and average score.

---

### Module E: Tuition & Payment Management

#### US-14 — Configure Tuition Rates & Recalculate Semester Tuition (Priority: P1)
**As a** Finance officer,
**I want to** configure the per-credit tuition rate for a semester and trigger tuition calculation for all registered students,
**So that** student tuition invoices accurately reflect current rates and registered credits.
*(Slide ref: Slides 7, 12)*

- **AC-14.1 (Update rate & recalculate — BR-13)**: Given a valid `rate > 0` for a semester, when Finance updates the rate and recalculates, then every student's `tuitions.total_amount = total_credits * rate` and `tuitions.status` (`UNPAID`/`PARTIAL`/`PAID`) are updated atomically.

#### US-15 — Record Payments, Track Tuition Debt & Produce Finance Reports (Priority: P1)
**As a** Finance officer (and Student viewing own tuition),
**I want to** record student tuition payments safely, view unpaid debtors, and generate semester financial summary reports,
**So that** payment records remain accurate and students with paid tuition immediately regain full registration/grade access.
*(Slide ref: Slides 7, 9, 12)*

- **AC-15.1 (Record valid payment — BR-14)**: Given a valid `tuition_id` and `0 < amount <= (total_amount - paid_amount)`, when Finance records a payment inside a transaction locking the tuition row with `FOR UPDATE`, then a row is inserted into `payments`, `tuitions.paid_amount` increases atomically, `tuitions.status` updates to `PARTIAL` or `PAID`, and `audit_logs` records the payment.
- **AC-15.2 (Overpayment or non-positive amount rejected — BR-14)**: Given `amount <= 0` or `amount > remaining_debt`, when payment is attempted, then transaction rolls back with a clear error message.
- **AC-15.3 (Debt tracking & finance summary)**: Finance can list all students with `total_amount > paid_amount` for a semester and view total billed, total collected, total outstanding, and paid/partial/unpaid student counts.
- **AC-15.4 (Student tuition view)**: A student can view their own tuition invoices per semester and payment receipts.

---

### Module F: System Administration & Audit Logs

#### US-16 — Manage User Accounts & Role Assignments (Priority: P1)
**As a** System Administrator,
**I want to** list user accounts, create new accounts, enable/disable accounts, and reassign roles,
**So that** access to the system is strictly controlled.
*(Slide ref: Slides 4, 13)*

- **AC-16.1 (Create account)**: Given unique username/email, password, full name, and valid role ID, when Admin creates the account, then password is stored as SHA-256 hex, account is created, and `audit_logs` records `INSERT`.
- **AC-16.2 (Toggle active / change role)**: When Admin disables an account or changes its role, the change persists immediately, takes effect on next login, and writes an entry to `audit_logs`.

#### US-17 — Inspect Database Audit Logs (Priority: P1)
**As a** System Administrator,
**I want to** inspect recent trigger-generated audit logs filtered by table name or paginated,
**So that** any data error or unauthorized attempt can be traced back to the exact record and actor.
*(Slide ref: Slide 13; Week 7)*

- **AC-17.1 (Automatic audit trail — BR-16)**: Whenever a row is inserted/updated in `registrations`, `grades`, `payments`, or `user_accounts`, a corresponding row automatically appears in `audit_logs` with `table_name`, `action`, `record_id`, `actor_user_id`, `detail`, and `created_at`.
- **AC-17.2 (Immutable audit log & isolated access — BR-16, BR-17)**: Because `fn_audit_row()` runs as `SECURITY DEFINER`, application roles need zero `INSERT`/`UPDATE`/`DELETE` privileges on `audit_logs`, and only `db_admin` (plus `readonly_report_role`) holds `SELECT` on `audit_logs`.

---

### Module G: Presentation Showcase, `psql` Console & Data Restore

#### US-18 — Showcase Summaries, Interactive `psql` Console, Live Query Demo & Per-Role Security Verification (Priority: P1)
**As a** presenter or evaluator during the 6-minute terminal demo and 2-minute live SQL Q&A,
**I want to** run pre-built terminal showcase summaries, inspect database schema/privileges/RLS (`\d`, `\d <table>`, `\dt`, `\dv`, `\di`, `\df`, `\du`, `\dp`, `\l`), execute arbitrary SQL or any of the 60 individual queries (`\run <son|bao|cong> [1..20]`), switch between `postgres`, `app_user`, and per-role DB logins, and restore clean seed/demo data cleanly,
**So that** every rubric requirement, concurrency race, RBAC restriction (`42501`), and RLS isolation policy can be demonstrated directly from the Java terminal without leaving data corrupted.
*(Ref: Final Evaluation Guideline Criteria 2 & 3)*

- **AC-18.1 (`app_user` gateway isolation & per-role switching — BR-16, BR-17)**: Option 2 (`showcaseMenu`) succeeds on `app_user` exclusively via `vw_open_sections` and `fn_demo_*` (`SECURITY DEFINER`), while executing `SELECT * FROM students`, `SELECT * FROM user_accounts`, `SELECT * FROM grades`, `SELECT * FROM tuitions`, `SELECT * FROM payments`, or `SELECT * FROM audit_logs` as `app_user` in Option 3 fails with SQLState `42501`. Logging in via Option 1 switches to the role's DB account (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) with session GUCs bound.
- **AC-18.2 (Row-Level Security isolation — BR-17)**: When connected as `db_student` with `app.current_student_id = '202417193'`, `SELECT * FROM students`, `SELECT * FROM registrations`, `SELECT * FROM vw_student_transcript`, and `SELECT * FROM vw_tuition_debt` return only `202417193` rows, whereas `SELECT * FROM user_accounts` still fails with `42501` (`password_hash` protected).
- **AC-18.3 (`psql`-style catalog inspection, `\run`, & `\restore`)**: In Option 3 SQL console, `\d` / `\d <table>` display columns, types, constraints, indexes, triggers, and RLS policies; `\l`, `\du`, `\dp [tbl]`, `\df`, `\di` list databases, roles, ACLs, routines, and indexes; `\run <son|bao|cong> <1..20>` displays and runs any member's SQL question live; `\restore` re-seeds `sql/04_seed_data.sql` (`180` students, `20` lecturers, `24` courses, `5` semesters, `1,637` registrations/grades) and `\reset` resets demo sections `101..106`.

---

## 5. Non-Functional Requirements (HUST Database Lab Standards)

- **NFR-01 (Plain Java JDBC, No Comments)**: Plain JDK 17+ (tested on JDK 25) project with `src/`, `lib/postgresql-42.7.x.jar`, `bin/`, no Maven/Gradle, clean separation (`App` = terminal UI only, `*Dao` = SQL only, `Db` = connection only, `record` DTOs), and **zero comments in `.java` source files**.
- **NFR-02 (PostgreSQL Security)**: Initial application gateway connects as locked-down `app_user` (`05_roles_security.sql`), switching on login via `Db.connectForRole(...)` to per-role DB logins with RLS (`BR-17`) and column-level privileges (`user_accounts.password_hash` never readable). All SQL queries use `PreparedStatement` `?` parameters and whitelisted sort identifiers.
- **NFR-03 (Query Performance)**: Foreign-key, composite, partial, and pattern-ops indexes defined in `03_indexes.sql` and verifiable with `EXPLAIN ANALYZE`.
- **NFR-04 (Error Handling)**: Catch `SQLException` and inspect `getSQLState()` (`23505`, `23503`, `23514`, `42501`, `40001`, `40P01`, `P0001`). Always `rollback()` on transaction failure and reset `autoCommit = true` in `finally`.

---

## 6. Pending Submission Media (Template Placeholders)

Core schema, SQL scripts, Java JDBC application, 60 individual queries, `Database Lab Final Presentation.pptx`, and report text (`docs/Bao_Cao_Bai_Tap_Lon.md`) are committed for teammate review. The following submission artifacts remain pending and are marked with template placeholders:

- **Individual query screenshots (60 images)**: `docs/screenshots/<son|bao|cong>/cau_01.png` .. `cau_20.png` (inline `*[Chèn ảnh chụp kết quả Câu N tại đây]*` slots in `docs/Bao_Cao_Bai_Tap_Lon.md`; directory template in `docs/screenshots/README.md`).
- **Demo videos (excluded from Git via `.gitignore`)**: 3 individual screen recordings (Sơn, Bảo, Công running 20 queries) and 1 group Java JDBC Terminal demo video.
- **Final PDF pagination**: Export `docs/Bao_Cao_Bai_Tap_Lon.md` (with embedded screenshots) to a `10–20` page PDF and replace `[...]` page placeholders in `docs/Phieu_Tong_Hop_Project.md`.
