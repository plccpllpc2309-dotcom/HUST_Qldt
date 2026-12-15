# Implementation Plan: Academic Management System Database (HUST QLDT)

**Feature Branch**: `001-academic-management`
**Specification**: [spec.md](spec.md)
**Data Model**: [data-model.md](data-model.md)
**Traceability Matrix**: [traceability-matrix.md](traceability-matrix.md)

---

## 1. Technical Context & Course Alignment

| Dimension | Choice | Rationale (HUST Database Lab Weeks 1–10) |
|---|---|---|
| Language & Runtime | Plain Java (JDK 17+, verified on OpenJDK 25) | Identical to `OneDrive_2026-12-13/10. Application/jobportal-ex`; no Maven/Gradle overhead |
| Database | PostgreSQL 18 (`academic_mgmt`) | Matches HUST lab environment; uses `BIGINT` for VND, `NUMERIC` for grades, `TIMESTAMP` for audit/windows |
| JDBC Driver | `lib/postgresql-42.7.x.jar` | Standard classpath setup (`javac -cp "lib/*" -d bin src/*.java`, `java -cp "bin;lib/*" App`) |
| DB Connection Roles | Gateway `app_user` (`app123`) → per-role logins (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) | Pre-login gateway denies direct table reads (`42501`); post-login switches to least-privilege role + RLS (`BR-16`, `BR-17`) |
| UI Mode | Terminal menu (`Scanner`, `switch` expressions) | Demo runs in terminal; no frontend required |
| Code Style | Simple `jobportal-ex` style, **no comments in `.java` files** | Directly follows user instruction and Week 10 rule: no SQL in `App`, no `System.out` in DAOs |

---

## 2. Project Directory Layout

```text
academic-mgmt/
├── .vscode/
│   └── settings.json
├── lib/
│   └── README.txt
├── sql/
│   ├── 00_create_databases.sql
│   ├── 01_schema.sql
│   ├── 02_views_triggers.sql
│   ├── 03_indexes.sql
│   ├── 04_seed_data.sql
│   ├── 05_roles_security.sql
│   ├── 06_demo_reset.sql
│   ├── 07_roles_reset.sql
│   └── individual/
│       ├── 202417193_bui_duc_son.sql
│       ├── 202417101_pham_duc_gia_bao.sql
│       └── 202417102_pham_le_cong.sql
├── docs/
│   ├── Phieu_Tong_Hop_Project.md
│   ├── Bao_Cao_Bai_Tap_Lon.md
│   └── Huong_Dan_Luyen_The_Bien_Doi.md
├── src/
│   ├── App.java
│   ├── Db.java
│   ├── UserSession.java
│   ├── Course.java
│   ├── ClassSection.java
│   ├── GradeRecord.java
│   ├── TuitionSummary.java
│   ├── AuditLog.java
│   ├── AuthDao.java
│   ├── AcademicDao.java
│   ├── RegistrationDao.java
│   ├── GradeDao.java
│   ├── FinanceDao.java
│   ├── AdminDao.java
│   ├── DemoDao.java
│   └── SqlConsoleDao.java
└── specs/
    └── 001-academic-management/
        ├── spec.md
        ├── data-model.md
        ├── plan.md
        ├── tasks.md
        └── traceability-matrix.md
```

---

## 3. Architecture & Responsibility Separation

### 3.1 Connection & Security Layer (`Db.java`, `AuthDao.java`)
- `Db.java`: Handles `Asia/Saigon` → `Asia/Ho_Chi_Minh` timezone safeguard (identical to `jobportal-ex/src/Db.java`), connects initial gateway `app_user` via `connect()`, custom logins via `connectAs(...)`, and switches to role-specific PostgreSQL logins via `connectForRole(roleName)` (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`).
- `AuthDao.java`: Hashes input passwords with SHA-256 hex, authenticates via `SELECT ... FROM fn_authenticate_user(?, ?)` (`SECURITY DEFINER`), and calls `bindRoleContext(roleConn, session)` / `bindConsoleContext(...)` to set `app.current_user_id`, `app.current_student_id`, and `app.current_lecturer_id` so audit triggers and RLS policies enforce per-user isolation.

### 3.2 Domain DAO Layer (`*Dao.java`)
Each DAO owns its SQL cleanly, using `PreparedStatement` with `?` parameters and `try-with-resources`:
- **`AcademicDao`**: Courses, prerequisites, curricula, semesters, registration window updates, class sections (open, assign room/lecturer, add schedule, cancel under-enrolled sections atomically), and paged section browsing with whitelisted `ORDER BY`.
- **`RegistrationDao`**: Student profile, curriculum lookup, open section search/paging, `registerClass` (wrapped in retry loop for SQLState `40001`/`40P01`, locking `class_sections` via `SELECT ... FOR UPDATE`, validating BR-01..BR-07 and BR-15, optional `pause` hook for live two-terminal race-condition demo, creating registration + initial grade row + calling `fn_recalculate_tuition`), `dropClass` (validating registration period + recalculating tuition), and student timetable view.
- **`GradeDao`**: Lecturer teaching schedule & section roster, `enterGrade` (blocked by trigger if `LOCKED`), `submitSectionGrades`, `approveAndLockGrades` (transactional completeness check + lock), `unlockGradeAuthorized` (`SET LOCAL app.allow_locked_grade_edit = 'true'`), `getStudentGrades` (enforces BR-15 unpaid tuition block), `getStudentGpaCpa`, `evaluateAcademicWarnings`, and `getGradeDistribution`.
- **`FinanceDao`**: `updateTuitionRate`, `recalculateSemesterTuition`, `listTuitionDebts`, `recordPayment` (transactional `SELECT ... FOR UPDATE` on `tuitions` preventing overpayment + atomic `paid_amount` update), `getStudentTuitions`, `getStudentPayments`, and `getFinanceReport`.
- **`AdminDao`**: `listRoles`, `listUsers`, `createUser`, `setUserActive`, `updateUserRole`, and `listAuditLogs` (filtered by optional table name, paginated).

### 3.3 Terminal Presentation Layer (`App.java`)
- Loops over login → role-dispatched menu (`studentMenu`, `lecturerMenu`, `academicMenu`, `financeMenu`, `adminMenu`) → logout or exit.
- Catches `SQLException` cleanly and prints `SQLState` + human-readable error message (mirroring `jobportal-ex/src/App.java`).
- Exposes `static void pause(String message)` for the Week 9/10 two-terminal concurrency demo on last-seat class registration.

---

## 4. Transaction & Concurrency Strategy

| Operation | Isolation / Lock Strategy | Failure Recovery |
|---|---|---|
| `RegistrationDao.registerClass` | `READ COMMITTED` + `SELECT ... FROM class_sections WHERE section_id = ? FOR UPDATE` | Retry up to 3 attempts on `40001` / `40P01`; `rollback()` on any rule failure or `SQLException` |
| `RegistrationDao.dropClass` | `READ COMMITTED` + `FOR UPDATE` on `registrations` row | `rollback()` on closed window or locked grade |
| `AcademicDao.cancelUnderEnrolledSections` | Single ACID transaction locking affected `OPEN` sections (`ORDER BY section_id FOR UPDATE` to avoid deadlock) | `rollback()` on error |
| `GradeDao.approveAndLockGrades` | Single ACID transaction verifying all active registrations have scores, then updating `grades` | `rollback()` if any student lacks scores |
| `GradeDao.unlockGradeAuthorized` | Single ACID transaction issuing `SET LOCAL app.allow_locked_grade_edit = 'true'` before updating `LOCKED → DRAFT` | Flag auto-resets at transaction end (`COMMIT`/`ROLLBACK`) |
| `FinanceDao.recordPayment` | Single ACID transaction locking `tuitions` via `SELECT ... FOR UPDATE`, checking remaining debt, inserting `payments`, atomically updating `tuitions` | `rollback()` on overpayment or DB error |

---

## 5. Verification Plan

1. **Java Compilation Check**: Compile all `src/*.java` with `javac -d bin src/*.java` (JDK 25) with zero errors and zero warnings.
2. **No-Comment Enforcement Check**: Automated regex scan over `src/*.java` verifying zero `//` and zero `/* ... */` comments.
3. **SQL Consistency & Coverage Check**: Verify all SQL tables, columns, views, functions, triggers, and grants referenced in Java DAOs match `sql/01_schema.sql`..`sql/05_roles_security.sql` exactly.
4. **Traceability Completeness Check**: Verify every User Story (`US-01`..`US-18`), Business Rule (`BR-01`..`BR-17`), and Acceptance Criterion (`AC-*`) maps cleanly to implemented Java methods and SQL objects in [traceability-matrix.md](traceability-matrix.md).
5. **Live Demo Script**: Document exact DBeaver setup and terminal walkthrough commands (including the 2-terminal `FOR UPDATE` race-condition demo and locked-grade protection demo) in `tasks.md` / README instructions.
