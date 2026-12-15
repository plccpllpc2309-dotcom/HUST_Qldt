# Traceability Matrix: Academic Management System Database (HUST QLDT)

**Feature Branch**: `001-academic-management`
**Source Presentation**: `Database Lab 1st Presentation (3).pdf`
**Related Spec-Kit Artifacts**: [spec.md](spec.md) | [data-model.md](data-model.md) | [plan.md](plan.md) | [tasks.md](tasks.md)

Use this matrix to trace any requirement forward to code/SQL, or trace any runtime error (`SQLState`, exception, or wrong output) backward from a Java method or database trigger to its Business Rule, Acceptance Criterion, User Story, and Presentation Slide.

---

## 1. Module & Function Traceability Matrix (Code → Spec → Slide)

| Module / Class | Function / Method | User Story | Business Rules | Acceptance Criteria | PostgreSQL Tables / Views / Functions / Triggers | Presentation Slide Ref |
|---|---|---|---|---|---|---|
| `Db` | `connect()`, `connectAs(String, String)`, `connectForRole(String)`, `defaultAdminUser()` | US-01, US-18 | BR-16, BR-17 | AC-01.1, AC-18.1 | Gateway `app_user` + per-role DB logins (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) in `05_roles_security.sql` | Slide 4, 13 (Week 10) |
| `AuthDao` | `sha256(String)` | US-01, US-16 | BR-16, BR-17 | AC-01.1, AC-16.1 | `user_accounts.password_hash` (column-protected) | Slide 9, 13 |
| `AuthDao` | `login(String, String)` | US-01, US-18 | BR-16 | AC-01.1, AC-01.2, AC-01.3, AC-18.1 | `fn_authenticate_user(VARCHAR, VARCHAR)` (`SECURITY DEFINER`) | Slide 4, 9, 13 |
| `AuthDao` | `bindRoleContext(Connection, UserSession)`, `bindConsoleContext(Connection, String, String)`, `bindSessionUser(int)` / `clearSessionUser()` | US-01, US-17, US-18 | BR-16, BR-17 | AC-01.1, AC-17.1, AC-18.2 | `set_config('app.current_user_id'/'app.current_student_id'/'app.current_lecturer_id', ...)`, `fn_audit_row()`, RLS policies | Slide 13 |
| `AcademicDao` | `searchCourses(String)` | US-02 | BR-16 | AC-02.4 | `courses`, `idx_courses_name_pattern` | Slide 11 |
| `AcademicDao` | `createCourse(...)` | US-02 | BR-09, BR-16 | AC-02.1, AC-02.2 | `courses`, `chk_course_weights` | Slide 11, 14 |
| `AcademicDao` | `addPrerequisite(String, String)` | US-02 | BR-02, BR-16 | AC-02.3 | `course_prerequisites`, `chk_no_self_prereq` | Slide 11, 14, 15 |
| `AcademicDao` | `listPrerequisites(String)` | US-02 | BR-02 | AC-02.3 | `course_prerequisites`, `courses` | Slide 11, 15 |
| `AcademicDao` | `listSemesters()` | US-03, US-14 | BR-06, BR-13 | AC-03.1, AC-14.1 | `semesters` | Slide 6, 11, 12 |
| `AcademicDao` | `createSemester(...)` | US-03 | BR-06, BR-13 | AC-03.1 | `semesters`, `chk_semester_dates`, `chk_reg_window` | Slide 6, 11 |
| `AcademicDao` | `updateRegistrationWindow(...)` | US-03 | BR-06 | AC-03.2 | `semesters`, `chk_reg_window` | Slide 6, 11 |
| `AcademicDao` | `openClassSection(...)` | US-04 | BR-04, BR-05, BR-16 | AC-04.1, AC-04.2 | `class_sections`, `rooms`, `trg_section_capacity_check`, `trg_audit_class_sections` | Slide 6, 11, 14 |
| `AcademicDao` | `updateSectionAssignment(...)` | US-04 | BR-04, BR-05, BR-16 | AC-04.1, AC-04.2, AC-04.3 | `class_sections`, `trg_section_capacity_check`, `trg_section_assign_conflict_check`, `trg_audit_class_sections` | Slide 6, 11, 14 |
| `AcademicDao` | `assignSectionSchedule(...)` | US-04 | BR-04, BR-16 | AC-04.3 | `schedules`, `class_sections`, `trg_schedule_conflict_check`, `idx_schedules_section` | Slide 6, 11, 14 |
| `AcademicDao` | `cancelUnderEnrolledSections(String)` | US-05 | BR-08, BR-13, BR-16 | AC-05.1, AC-05.2 | `class_sections` (`FOR UPDATE`), `registrations`, `fn_recalculate_tuition()`, `trg_audit_class_sections`, `trg_audit_registrations` | Slide 6, 11 |
| `AcademicDao` | `listAllSections(String, String, int, int)` | US-04, US-06 | BR-16 | AC-06.2 | `class_sections`, `courses`, `lecturers`, `schedules`, `idx_sections_sem_status` | Slide 11 (Week 10 Lab 2–3) |
| `RegistrationDao` | `getStudentProfile(String)` | US-09 | BR-07, BR-12 | AC-09.1 | `students`, `user_accounts`, `programs` | Slide 9, 15 |
| `RegistrationDao` | `getStudentCurriculum(String)` | US-06 | BR-02 | AC-06.1 | `students`, `curricula`, `courses`, `course_prerequisites` | Slide 9, 15 |
| `RegistrationDao` | `searchOpenSections(String, String)` | US-06 | BR-16 | AC-06.2 | `vw_open_sections`, `idx_sections_open_course` | Slide 9 (Week 10 Lab 2) |
| `RegistrationDao` | `listOpenSections(String, int, int)` | US-06 | BR-16 | AC-06.2 | `vw_open_sections`, `idx_sections_sem_status` | Slide 9 (Week 10 Lab 3) |
| `RegistrationDao` | `registerClass(String, int, boolean)` / `registerClassOnce(...)` | US-07 | BR-01, BR-02, BR-03, BR-05, BR-06, BR-07, BR-13, BR-15, BR-16, BR-17 | AC-07.1, AC-07.2, AC-07.3, AC-07.4, AC-07.5, AC-07.6, AC-07.7, AC-07.8 | `class_sections` (`FOR UPDATE OF cs`), `semesters`, `tuitions`, `registrations`, `fn_section_enrolled_count()`, `uq_reg_student_section_active`, `idx_reg_section_active`, `course_prerequisites`, `schedules`, `students`, `grades`, `trg_reg_no_dup_course`, `trg_audit_registrations`, `fn_recalculate_tuition()` | Slide 6, 7, 9, 14 (Week 9–10 Lab 3) |
| `RegistrationDao` | `dropClass(String, int)` | US-08 | BR-06, BR-11, BR-13, BR-16 | AC-08.1, AC-08.2 | `registrations` (`FOR UPDATE OF r`), `semesters`, `grades`, `fn_recalculate_tuition()`, `trg_audit_registrations` | Slide 6, 9 |
| `RegistrationDao` | `getStudentTimetable(String, String)` | US-09 | BR-03 | AC-09.1 | `vw_student_timetable`, `idx_reg_student_status`, `idx_schedules_section` | Slide 9 |
| `GradeDao` | `getLecturerSchedule(String, String)` | US-10 | BR-04 | AC-10.1 | `class_sections`, `courses`, `schedules`, `idx_sections_lecturer` | Slide 10 |
| `GradeDao` | `getSectionRoster(String, int)` | US-10, US-12 | BR-16 | AC-10.1, AC-12.1 | `class_sections`, `vw_student_transcript` | Slide 10, 11 |
| `GradeDao` | `enterGrade(String, int, BigDecimal, BigDecimal)` | US-11 | BR-09, BR-10, BR-11, BR-16 | AC-11.1, AC-11.2, AC-11.3 | `grades`, `registrations`, `class_sections`, `trg_grade_calc_and_lock`, `trg_audit_grades` | Slide 6, 10, 14 |
| `GradeDao` | `submitSectionGrades(String, int)` | US-11 | BR-10, BR-11, BR-16 | AC-11.4 | `grades`, `registrations`, `class_sections`, `trg_audit_grades` | Slide 6, 10 |
| `GradeDao` | `approveAndLockGrades(int, int)` | US-12 | BR-11, BR-16 | AC-12.1, AC-12.2 | `grades`, `registrations`, `trg_grade_calc_and_lock`, `trg_audit_grades` | Slide 6, 11, 14 |
| `GradeDao` | `unlockGradeAuthorized(int)` | US-12 | BR-11, BR-16 | AC-12.3 | `set_config('app.allow_locked_grade_edit', 'true', true)`, `grades`, `trg_grade_calc_and_lock`, `trg_audit_grades` | Slide 11, 14 |
| `GradeDao` | `hasUnpaidTuition(String, String)` | US-13 | BR-15 | AC-13.1 | `tuitions`, `idx_tuitions_sem_status` | Slide 7, 9 |
| `GradeDao` | `getStudentGrades(String, String)` | US-13 | BR-10, BR-15 | AC-13.1 | `vw_student_transcript` | Slide 7, 9 |
| `GradeDao` | `getStudentGpaAndCpa(String, String)` | US-13 | BR-12, BR-15 | AC-13.1 | `vw_student_gpa`, `vw_student_cpa` | Slide 7, 9 |
| `GradeDao` | `evaluateAcademicWarnings(String)` | US-13 | BR-07, BR-12 | AC-13.2 | `fn_evaluate_academic_warnings()`, `vw_student_cpa`, `students` | Slide 7, 11 |
| `GradeDao` | `getGradeDistribution(String)` | US-13 | BR-10 | AC-13.3 | `vw_grade_distribution` | Slide 11 |
| `FinanceDao` | `updateTuitionRate(String, long)` | US-14 | BR-13 | AC-14.1 | `semesters` | Slide 7, 12 |
| `FinanceDao` | `recalculateSemesterTuition(String)` | US-14 | BR-13 | AC-14.1 | `registrations`, `tuitions`, `fn_recalculate_tuition()` | Slide 7, 12 |
| `FinanceDao` | `listTuitionDebts(String, boolean)` | US-15 | BR-13, BR-15 | AC-15.3 | `vw_tuition_debt`, `idx_tuitions_sem_status` | Slide 7, 12 |
| `FinanceDao` | `recordPayment(int, long, String, int, String)` | US-15 | BR-13, BR-14, BR-16 | AC-15.1, AC-15.2 | `tuitions` (`FOR UPDATE`), `payments`, `trg_audit_payments` | Slide 7, 12 |
| `FinanceDao` | `getStudentTuitions(String)` | US-15 | BR-13, BR-15 | AC-15.4 | `vw_tuition_debt` | Slide 9 |
| `FinanceDao` | `getStudentPayments(String)` | US-15 | BR-14 | AC-15.4 | `payments`, `tuitions`, `idx_payments_tuition` | Slide 9 |
| `FinanceDao` | `getFinanceReport(String)` | US-15 | BR-13 | AC-15.3 | `tuitions`, `idx_tuitions_sem_status` | Slide 12 |
| `AdminDao` | `listRoles()` | US-16 | BR-16 | AC-16.1 | `roles` | Slide 4, 13 |
| `AdminDao` | `listUsers()` | US-16 | BR-16 | AC-16.1 | `user_accounts`, `roles` | Slide 4, 13 |
| `AdminDao` | `createUser(...)` | US-16 | BR-16 | AC-16.1 | `user_accounts`, `trg_audit_user_accounts` | Slide 4, 13 |
| `AdminDao` | `setUserActive(int, boolean)` | US-16 | BR-16 | AC-16.2 | `user_accounts`, `trg_audit_user_accounts` | Slide 4, 13 |
| `AdminDao` | `updateUserRole(int, int)` | US-16 | BR-16 | AC-16.2 | `user_accounts`, `trg_audit_user_accounts` | Slide 4, 13 |
| `AdminDao` | `listAuditLogs(String, int, int)` | US-17 | BR-16 | AC-17.1, AC-17.2 | `audit_logs`, `idx_audit_table_time` | Slide 13 (Week 7) |
| `DemoDao` | `databaseScaleSummary()`, `topOpenSections(String)`, `topStudentsByCpa(int)`, `courseGradeDistribution(String)`, `semesterTuitionOverview(String)` | US-06, US-13, US-15, US-18 | BR-10, BR-12, BR-13, BR-16 | AC-06.2, AC-13.3, AC-15.3, AC-18.1 | `fn_demo_scale_summary()`, `vw_open_sections`, `fn_demo_top_cpa(INT)`, `fn_demo_grade_distribution(VARCHAR)`, `fn_demo_tuition_overview(VARCHAR)` (`SECURITY DEFINER`) | Slides 9, 11, 12 (Final Rubric Criterion 3) |
| `SqlConsoleDao` | `executeSql(String)`, `executeScriptFile(String)`, `restoreOriginalData()`, `resetDemoData()`, `listTables()`, `listViews()`, `listRelations()`, `describeRelation(String)`, `listDatabases()`, `listRolesInfo()`, `listPrivileges(String)`, `listRoutines()`, `listIndexes()`, `listIndividualQueries(String)`, `runIndividualQuery(String, int)`, `splitSqlStatements(String)`, `isStatementComplete(String)` | US-01..US-18 | BR-16, BR-17 | AC-01.1..AC-18.3 | Executes arbitrary SQL (`SELECT`/`DML`/`DDL`/`CALL`/`DO $$`), `pg_catalog` inspection (`\d`, `\l`, `\du`, `\dp`, `\df`, `\di`), `\run`, and `sql/04_seed_data.sql` / `sql/06_demo_reset.sql` restore | Final Rubric Criterion 2 & 3 |
| `App` | `main`, `showcaseMenu`, `sqlConsoleMenu`, `connectRoleConsole`, `runSqlRepl`, `handleRunCommand`, `studentMenu`, `lecturerMenu`, `academicMenu`, `financeMenu`, `adminMenu`, `browse*`, `pause`, `printSqlError` | US-01..US-18 | BR-15, BR-16, BR-17 | AC-01.1..AC-18.3 | Switches to `Db.connectForRole(...)` on login; delegates all SQL to DAOs; runs Mode 2 Showcase and Mode 3 `psql`-style console | Slides 4, 9–13 |

---

## 2. Error-Diagnostic Reverse Traceability (Troubleshooting Guide)

When an error happens in the terminal or PostgreSQL, locate the `SQLState` or message below to trace immediately back to the root cause, code, and spec rule:

| Observed Error / `SQLState` | Triggered Rule | Affected AC | Exact Code / SQL Location to Inspect | Cause & Resolution |
|---|---|---|---|---|
| `SQLState 23505` (unique violation) on `registrations` | BR-01 | AC-07.2 | `03_indexes.sql` (`uq_reg_student_section_active`), `02_views_triggers.sql` (`trg_reg_no_dup_course`), `RegistrationDao.registerClassOnce` | Student tried registering twice for the same section or course in the same semester; verify existing active registration. |
| `SQLState 23505` on `user_accounts` / `courses` / `class_sections` | BR-16 | AC-02.1, AC-04.1, AC-16.1 | `01_schema.sql` (`UNIQUE` constraints), `AdminDao.createUser`, `AcademicDao.createCourse` | Duplicate username, email, course_id, or section_code. |
| `SQLState 23503` (foreign key violation) | Data Integrity | AC-02.3, AC-04.1, AC-16.1 | `01_schema.sql` (`REFERENCES ...`), calling DAO | Referenced `faculty_id`, `course_id`, `semester_id`, `lecturer_id`, `room_id`, or `role_id` does not exist. |
| `SQLState 23514` (check violation) on `courses` or `grades` | BR-09 | AC-02.2, AC-11.2 | `01_schema.sql` (`chk_course_weights`, `chk_grade_weights`, score `BETWEEN 0 AND 10`) | Weights do not sum to `1.00`, score outside `[0, 10]`, or `min_capacity > max_capacity` / `end_date <= start_date`. |
| `SQLState P0001`: `Section max_capacity (...) exceeds room ... capacity` | BR-05 | AC-04.2 | `02_views_triggers.sql` (`fn_check_section_capacity` / `trg_section_capacity_check`), `AcademicDao.openClassSection` | Reduce `max_capacity` or choose a larger room from `rooms`. |
| `SQLState P0001`: `Room ... conflict` / `Lecturer ... timetable conflict` | BR-04 | AC-04.3 | `02_views_triggers.sql` (`fn_check_schedule_conflict`, `fn_check_section_assign_conflict`), `AcademicDao.assignSectionSchedule` | Overlapping `(day_of_week, start_period..end_period)` in the same semester; pick a free slot/room/lecturer. |
| `SQLState P0001`: `Locked grade (grade_id=...) cannot be modified without authorization` | BR-11 | AC-11.3, AC-12.3 | `02_views_triggers.sql` (`fn_grade_calc_and_lock` / `trg_grade_calc_and_lock`), `GradeDao.enterGrade` | Grade is already `LOCKED`; Academic Affairs must run authorized unlock (`GradeDao.unlockGradeAuthorized`) first. |
| `SQLState 42501` (insufficient privilege) | BR-16, BR-17 | AC-17.2, AC-18.1, AC-18.2 | `05_roles_security.sql` (`REVOKE`/`GRANT`, column-level `user_accounts`) | Expected block when `app_user` queries sensitive tables (`students`, `user_accounts`, `grades`, `tuitions`, `payments`, `audit_logs`), or any role queries `SELECT * FROM user_accounts` (`password_hash`). |
| `SQLState 40001` or `40P01` (serialization / deadlock) | BR-05 | AC-07.8 | `RegistrationDao.registerClass` (retry loop), `AcademicDao.cancelUnderEnrolledSections` (`ORDER BY section_id FOR UPDATE`) | Concurrent contention; `RegistrationDao.registerClass` automatically retries up to 3 times. |
| `"Class section is full"` | BR-05 | AC-07.7 | `RegistrationDao.registerClassOnce` (`FOR UPDATE OF cs` + count check) | Expected outcome for losing terminal in last-seat concurrency race. |
| `"Missing prerequisite(s): ..."` | BR-02 | AC-07.3 | `RegistrationDao.registerClassOnce`, `course_prerequisites`, `grades` | Student has no `LOCKED` passing grade (`letter_grade <> 'F'`) for prerequisite course(s). |
| `"Timetable conflict with section ..."` | BR-03 | AC-07.4 | `RegistrationDao.registerClassOnce`, `schedules`, `registrations` | Chosen section overlaps with student's existing registered class in the same semester. |
| `"Credit limit exceeded (...)"` | BR-07, BR-12 | AC-07.5, AC-13.2 | `RegistrationDao.registerClassOnce`, `students.max_credits_allowed`, `fn_evaluate_academic_warnings` | Adding course exceeds student's `max_credits_allowed` (possibly lowered by `WARNING_1`/`2`/`3`). |
| `"Blocked: unpaid tuition debt ..."` | BR-15 | AC-07.6, AC-13.1 | `RegistrationDao.registerClassOnce`, `GradeDao.hasUnpaidTuition`, `App.studentMenu` | Student has unpaid debt (`total_amount > paid_amount`); Finance must record payment (`FinanceDao.recordPayment`). |
| `"Payment exceeds remaining debt"` | BR-14 | AC-15.2 | `FinanceDao.recordPayment` (`FOR UPDATE` on `tuitions`) | Entered payment amount exceeds `total_amount - paid_amount`. |
| `"Registration period is closed"` | BR-06 | AC-08.2 | `RegistrationDao.registerClassOnce`, `RegistrationDao.dropClass`, `semesters.reg_start/reg_end` | `CURRENT_TIMESTAMP` outside semester registration window; Academic Affairs can extend via `AcademicDao.updateRegistrationWindow`. |

---

## 3. Database Objects Traceability (SQL → Spec → Slide)

| SQL Script | Object | Type | Mapped Business Rules / Entities | Slide Ref |
|---|---|---|---|---|
| `01_schema.sql` | `roles`, `user_accounts`, `students`, `lecturers` | Tables (4) | Actors entities; BR-07, BR-12, BR-16 | Slide 4, 15 |
| `01_schema.sql` | `faculties`, `programs`, `courses`, `curricula`, `course_prerequisites` | Tables (5) | Academics entities + self-ref prerequisite; BR-02, BR-09 | Slide 14, 15 |
| `01_schema.sql` | `semesters`, `rooms`, `class_sections`, `schedules` | Tables (4) | Scheduling entities; BR-04, BR-05, BR-06, BR-08 | Slide 6, 14, 15 |
| `01_schema.sql` | `registrations`, `grades`, `tuitions`, `payments`, `audit_logs` | Tables (5) | Transaction entities + Admin Audit; BR-01, BR-09..BR-16 | Slide 7, 13, 15 |
| `02_views_triggers.sql` | `vw_open_sections` + 5 `security_invoker` views + `vw_grade_distribution` | Views (7) | US-06, US-09, US-10, US-13, US-15, US-18; BR-10, BR-12, BR-13, BR-17 | Slides 6, 7, 9–12 |
| `02_views_triggers.sql` | `trg_section_capacity_check`, `trg_schedule_conflict_check`, `trg_section_assign_conflict_check`, `trg_reg_no_dup_course`, `trg_grade_calc_and_lock`, `trg_audit_*`, `trg_touch_*` | Triggers (14) | BR-01, BR-04, BR-05, BR-10, BR-11, BR-16 | Slides 6, 11, 13, 14, 16 |
| `02_views_triggers.sql` | `fn_recalculate_tuition`, `fn_evaluate_academic_warnings`, `fn_authenticate_user`, `fn_section_enrolled_count`, `fn_demo_*` + `sp_cancel_under_enrolled_sections`, `sp_lock_section_grades`, `sp_record_tuition_payment` | Functions (15) & Procedures (3) | US-18; BR-05, BR-07, BR-08, BR-11, BR-12, BR-13, BR-14, BR-16, BR-17 | Slides 7, 11, 12, 16 |
| `03_indexes.sql` | `uq_reg_student_section_active` + 11 B-Tree/Composite/Partial/Pattern indexes | Indexes (12) | BR-01 + query & lock performance (NFR-03) | Slide 14 (Week 8–9) |
| `04_seed_data.sql` | HUST QLDT realistic bulk dataset (`15` named + `165` bulk = `180` `students`, `7` named + `13` bulk = `20` `lecturers`, `24` `courses`, `5` semesters, `1,637` `registrations` & `grades`, `IT-E7`/`IT-1`/`IT-2`) | Seed Data | Satisfies Rubric Criterion 2c (`>= 1,000` rows) & enables AC-01.1..AC-18.3 | Slides 1, 3, 16 |
| `05_roles_security.sql` | Locked-down `app_user` + 6 per-role logins (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) + `readonly_report_role`, `academic_role`, `finance_role`, `academic_lan`, `finance_minh` + column ACLs + RLS `CREATE POLICY` on 6 tables | Roles & RLS Policies | BR-16, BR-17, NFR-02, US-18 | Slides 4, 13 (Week 9–10) |
| `06_demo_reset.sql` | Idempotent demo reset (`BEGIN; ... DO $$ ... COMMIT; ANALYZE;`) matching `w9_trans_setup.sql` | Reset Script | Resets section `101` (2/3), `105` (1/5), `202410001` debt, `202410002` status for repeat demos | Slides 6, 7, 14 (Week 9–10) |
| `07_roles_reset.sql` | Role teardown (`REASSIGN OWNED` → `DROP OWNED` → `DROP ROLE`) matching `w9_trans_reset.sql` | Reset Script | Clean rollback of project roles before re-running `05_roles_security.sql` | Slide 13 (Week 9) |

---

## 4. Presentation Slide Coverage Summary (`Database Lab 1st Presentation (3).pdf`)

| Slide # | Presentation Topic | Status in Core Demo v1 | Mapped Spec IDs |
|---|---|---|---|
| Slide 1–3 | Problem statement, HUST QLDT objectives | Implemented (Core Demo Scope) | Section 1 |
| Slide 4 | 6 User Groups / Actors | Implemented (`roles` + 5 menus, Academic Affairs & Faculty Staff sharing Academic menu with privilege split) | ACT-01..ACT-06, US-01 |
| Slide 6 | Academic setup, Course registration (4 rules, add/drop, cancel under-enrolled), Teaching & assessment (weighted scores, 10/letter/4.0, lock) | Core Implemented (attendance & grade review requests deferred) | US-02..US-08, US-11..US-12; BR-01..BR-11 |
| Slide 7 | Tuition management (calc, payment, unpaid restriction), Academic results & warnings (GPA/CPA, credit debt warnings) | Core Implemented (graduation review deferred) | US-13..US-15; BR-12..BR-15 |
| Slide 9 | Student functionalities | Core Implemented (exam schedule & requests deferred) | US-01, US-06..US-09, US-13, US-15 |
| Slide 10 | Lecturer functionalities | Core Implemented (attendance & file export deferred) | US-10, US-11 |
| Slide 11 | Academic Affairs / Faculty functionalities | Core Implemented (exam scheduling & graduation review deferred) | US-02..US-05, US-12, US-13 |
| Slide 12 | Finance functionalities | Fully Implemented | US-14, US-15 |
| Slide 13 | Administrator functionalities | Core Implemented (OS-level backup script deferred) | US-01, US-16, US-17 |
| Slide 14 | All 5 Key Business Rules | **100% Implemented & Enforced in PostgreSQL + Java** | BR-01, BR-02, BR-03, BR-04, BR-05, BR-09, BR-11 |
| Slide 15 | All 16 Core Entities + 5 Key Relationships | **100% Implemented in `01_schema.sql`** | `data-model.md` |
| Slide 16 | Constraints, triggers, stored procedures, sample data, queries | **100% Implemented in `sql/01..05`** | `sql/*.sql` |
