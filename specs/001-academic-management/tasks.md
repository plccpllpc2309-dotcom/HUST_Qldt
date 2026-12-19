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


## Phase 5: Final Evaluation Guideline Refactor (`Hướng dẫn đánh giá cuối kỳ – Bài tập lớn.pdf`)
- [x] **T020** Add `sql/00_create_databases.sql` creating both `academic_mgmt` and empty `kiemtra`.
- [x] **T021** Refactor `sql/01_schema.sql`, `sql/02_views_triggers.sql`, `sql/03_indexes.sql`, `RegistrationDao.java`, and `FinanceDao.java` to strict 3NF (remove redundant `course_id`/`semester_id` from `registrations`, add duplicate-course trigger `trg_reg_no_dup_course`, auto-default grade weights, add 3 stored procedures `sp_cancel_under_enrolled_sections`, `sp_lock_section_grades`, `sp_record_tuition_payment`).
- [x] **T022** Upgrade `sql/04_seed_data.sql` to `2,190` `registrations` & `grades` (`> 1,000` required), `1,392` `tuitions`, `~1,130` `payments`, `400` `students`, and scope `06_demo_reset.sql` safely to demo sections `101..106`.
- [x] **T023** Add `src/DemoDao.java` and showcase menu in `src/App.java` for the 6-minute terminal demo (`>= 3` queries).
- [x] **T024** Create 3 non-overlapping 20-query SQL files (`sql/individual/202417193_bui_duc_son.sql`, `202417101_pham_duc_gia_bao.sql`, `202417102_pham_le_cong.sql`) covering `10 CB` (`7 SELECT + 3 DML`) and all `10 NC` techniques.
- [x] **T025** Author `docs/Phieu_Tong_Hop_Project.md`, `docs/Bao_Cao_Bai_Tap_Lon.md`, and `docs/Huong_Dan_Luyen_The_Bien_Doi.md`, sync Spec-Kit docs, and re-verify compilation + checks.
- [x] **T026** Add `Db.connectAs`/`Db.defaultAdminUser`, `src/SqlConsoleDao.java`, and Option 3 (`sqlConsoleMenu` + `runSqlRepl` with `psql`-formatted output, `\dt`, `\dv`, `\reset`, `\restore`, `\f`) in `src/App.java`.

## Phase 6: Strict `app_user` Lockdown, Per-Role DB Accounts + RLS, Expanded Fictional Seed Data & Enhanced `psql` Console
- [x] **T027** Update `sql/02_views_triggers.sql`, `sql/05_roles_security.sql`, and `sql/07_roles_reset.sql` — lock down `app_user` to catalog + `SECURITY DEFINER` gateway/showcase functions (`42501` on direct student/account/grade/tuition/payment/audit queries), add per-role DB logins (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`), column-level ACLs hiding `password_hash`, `WITH (security_invoker = true)` views, and PostgreSQL Row-Level Security (`CREATE POLICY`) on 6 sensitive tables.
- [x] **T028** Expand `sql/04_seed_data.sql` to `15` named fictional students (`sv_son`, `sv_bao`, `sv_cong`, `sv_an`, `sv_binh`, `sv_chi`..`sv_oanh`), `7` named fictional lecturers (`gv001`..`gv007`), `24` HUST courses, `109` sections across `5` semesters (`20241`..`20261`), and `165` bulk students (`180` students total, `1,637` registrations & grades `>= 1,000`), preserving all demo scenarios in `06_demo_reset.sql`.
- [x] **T029** Upgrade `Db.java` (`connectForRole`), `AuthDao.java` (`fn_authenticate_user`, `bindRoleContext`, `bindConsoleContext`), `RegistrationDao.java` (`fn_section_enrolled_count`), `DemoDao.java` (`fn_demo_*`), `SqlConsoleDao.java` (`\d`, `\d <name>`, `\l`, `\du`, `\dp`, `\df`, `\di`, `\run <son|bao|cong> [N]`), and `App.java` (per-role DB connection switching + Mode 3 role test option).
- [x] **T030** Add `US-18`, `BR-17`, and `AC-18.1..AC-18.3` to `spec.md`, update Spec-Kit & `docs/`, compile with `-Xlint:all`, and re-run `ParserCheck` + `verify_final_eval.py`.

## Phase 7: Final Presentation, Query Polish & Pending Media
- [x] **T031** Finalize 11-slide `Database Lab Final Presentation.pptx` + `.pdf` (strict-3NF `sql/ERD.png` + original Công CTE), restore Công's original 20 queries (`202417102_pham_le_cong.sql`), export 15-page `docs/Bao_Cao_Bai_Tap_Lon.pdf` (all 60 queries) and 1-page `docs/Phieu_Tong_Hop_Project.pdf`, keep pure-VN descriptions, CLI ASCII rendering (`SqlConsoleDao.toPlainAscii`), and masked CLI password input (`App.readPassword`).
- [ ] **T032** Capture pending media: 60 individual query result screenshots (`docs/screenshots/<son|bao|cong>/cau_01..20.png`), 3 individual screen-recording videos, and 1 group Java JDBC Terminal demo video.
- [ ] **T033** Embed captured screenshots into `docs/Bao_Cao_Bai_Tap_Lon.md`, re-export final report PDF (`10–20` pages), and update page numbers in `docs/Phieu_Tong_Hop_Project.md` + `.pdf` if pagination shifts.
