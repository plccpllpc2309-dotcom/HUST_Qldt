# Tasks: Academic Management System Database (HUST QLDT)

**Feature**: `001-academic-management`
**Plan**: [plan.md](plan.md)
**Spec**: [spec.md](spec.md)
**Traceability Matrix**: [traceability-matrix.md](traceability-matrix.md)

---

## Phase 1: Specification & Design (Spec-Kit)
- [x] **T001** Author [spec.md](spec.md) with actors, `BR-01`..`BR-16`, `US-01`..`US-17`, and `AC-*` linked to `Database Lab 1st Presentation (3).pdf`.
- [x] **T002** Author [data-model.md](data-model.md) covering all 16 Slide 15 entities + `course_prerequisites` + `audit_logs`, views, triggers, functions, and indexes.
- [x] **T003** Author [plan.md](plan.md) and [tasks.md](tasks.md).

## Phase 2: PostgreSQL Database Scripts (`sql/`)
- [x] **T004** Write `sql/01_schema.sql` — 18 normalized tables with `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK` (`BR-09`), and `DEFAULT` constraints.
- [x] **T005** Write `sql/02_views_triggers.sql` — 7 views (`vw_*`), capacity/conflict/grade-calc-lock/audit triggers (`BR-04`, `BR-05`, `BR-10`, `BR-11`, `BR-16`), and stored functions (`fn_recalculate_tuition`, `fn_evaluate_academic_warnings`).
- [x] **T006** Write `sql/03_indexes.sql` — partial unique index (`BR-01`), composite/partial/FK/pattern-ops indexes (HUST Week 8).
- [x] **T007** Write `sql/04_seed_data.sql` — realistic HUST QLDT sample data (`IT-E7` Global ICT, `IT-1`, `IT-2`, `sv_son = 202417193`, `sv_bao = 202417101`, `sv_cong = 202417102`, HUST courses, prerequisite chains, locked `20251` grades, open `20261` semester with section `101` at 2/3 capacity for 2-terminal concurrency demo, unpaid-debt student `202410001`, warning student `202410002`).
- [x] **T008** Write `sql/05_roles_security.sql`, `sql/06_demo_reset.sql`, and `sql/07_roles_reset.sql` — least-privilege `app_user` (`app123`), Week 9 RBAC roles, idempotent demo state reset (`w9_trans_setup` style), and role reset (`w9_trans_reset` style).

## Phase 3: Plain Java JDBC Backend (`src/`, `.vscode/`, `lib/`)
- [x] **T009** Create `.vscode/settings.json` and `lib/README.txt` matching `jobportal-ex`.
- [x] **T010** Implement `src/Db.java` and record DTOs (`UserSession.java`, `Course.java`, `ClassSection.java`, `GradeRecord.java`, `TuitionSummary.java`, `AuditLog.java`) — no comments.
- [x] **T011** Implement `src/AuthDao.java` (`US-01`) — SHA-256 login, role/profile lookup, `app.current_user_id` session binding.
- [x] **T012** Implement `src/AcademicDao.java` (`US-02`..`US-05`) — courses, prerequisites, semesters, sections, schedules, under-enrolled cancellation, paged browsing with whitelisted sort.
- [x] **T013** Implement `src/RegistrationDao.java` (`US-06`..`US-09`) — curriculum, open section search/paging, concurrency-safe `registerClass` (`FOR UPDATE` + retry `40001`/`40P01` + optional demo pause), `dropClass`, timetable.
- [x] **T014** Implement `src/GradeDao.java` (`US-10`..`US-13`) — teaching schedule, roster, component grade entry, submit, approve/lock, authorized unlock, student grades with BR-15 check, GPA/CPA, warning evaluation, grade distribution.
- [x] **T015** Implement `src/FinanceDao.java` (`US-14`, `US-15`) — rate configuration, batch tuition recalculation, debt listing, transactional `recordPayment` with `FOR UPDATE`, student tuition/payments, finance report.
- [x] **T016** Implement `src/AdminDao.java` (`US-16`, `US-17`) — account CRUD/toggle/role reassignment and filtered/paged audit log viewer.
- [x] **T017** Implement `src/App.java` — clean role-dispatched terminal UI with `Scanner`, `switch` expressions, `pause(...)`, and `SQLState` reporting.

## Phase 4: Traceability Matrix & Verification
- [x] **T018** Author [traceability-matrix.md](traceability-matrix.md) mapping every Java class/method and SQL object back to `US-*`, `BR-*`, `AC-*`, and Presentation Slide #.
- [x] **T019** Compile all Java sources with `javac -Xlint:all -d bin src/*.java`, verify zero comments across `src/*.java`, and cross-check every SQL identifier and traced method name.
