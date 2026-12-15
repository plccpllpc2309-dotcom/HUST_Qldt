# Academic Management System (HUST QLDT) — PostgreSQL + Java JDBC Terminal Demo

Refactored to strictly follow **Hướng dẫn đánh giá cuối kỳ – Bài tập lớn.pdf** (18 3NF tables, `1,637` main-table rows, stored procedures with `CALL`, `DemoDao` terminal showcase, `3 × 20` non-overlapping SQL scripts, 5-part report, 1-page project summary sheet, strict `app_user` gateway lockdown + per-role DB logins + PostgreSQL RLS).

## 1. Setup PostgreSQL Databases (DBeaver or `psql`)

1. Connect to `postgres` as superuser `postgres` and run [sql/00_create_databases.sql](sql/00_create_databases.sql) to create both **`academic_mgmt`** and empty **`kiemtra`** (required for Backup/Restore live evaluation).
2. Connect to **`academic_mgmt`** as `postgres` and execute the scripts in `sql/` in exact order (`Alt+X` in DBeaver):
   1. `sql/01_schema.sql` — 18 normalized tables in strict 3NF (zero redundant columns in `registrations`)
   2. `sql/02_views_triggers.sql` — 7 views (`5` `security_invoker`), 15 functions (`SECURITY DEFINER` auth/showcase/RLS helpers), 3 stored procedures (`CALL`), 14 triggers
   3. `sql/03_indexes.sql` — 12 indexes
   4. `sql/04_seed_data.sql` — `180` students (`15` named + `165` bulk), `20` lecturers (`7` named + `13` bulk), `24` HUST courses, `5` semesters, `109` class sections, `1,637` registrations, `1,637` grades, `833` tuitions, `~667` payments
   5. `sql/05_roles_security.sql` — locked-down `app_user` gateway (`app123`) + 6 per-role DB accounts (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`) + Week 9 RBAC roles + column ACLs (`password_hash` hidden) + RLS policies on 6 sensitive tables
3. Optional reset scripts:
   - `sql/06_demo_reset.sql` — resets demo scenarios (`section 101` to 2/3, `section 105` to 1/5, `sv_an` debt, `sv_binh` warning status) while preserving the `1,637` seed rows.
   - `sql/07_roles_reset.sql` — drops all RLS policies and project roles cleanly before re-running `05_roles_security.sql`.

## 2. Add JDBC Driver & Run in Terminal

1. Ensure `postgresql-42.7.x.jar` is in `lib/` (already present: `lib/postgresql-42.7.15.jar`).
2. Compile and run from `academic-mgmt/`:
   ```powershell
   javac -cp "lib/*" -d bin src/*.java
   java -cp "bin;lib/*" App
   ```
   - Option **`1` (Login by role)**: authenticates via `app_user` (`fn_authenticate_user`), then automatically switches to the role's PostgreSQL account (`db_student`/`db_lecturer`/`db_academic`/`db_faculty`/`db_finance`/`db_admin`) with `app.current_user_id`/`app.current_student_id`/`app.current_lecturer_id` bound for RLS & audit.
   - Option **`2` (Presentation showcase queries)**: 5 pre-built summary queries (`fn_demo_*` + `vw_open_sections`) for the 6-minute presentation (`>= 3` required).
   - Option **`3` (Interactive SQL console)**: `psql`-style prompt (`<role>@academic_mgmt=> `) supporting multi-line SQL, `DO $$ ... $$;`, `CALL ...;`, table output, and built-in data restore:
     - Mode `1`: connect as `postgres` / custom DB user (full SQL, `\run`, `\restore`, `\reset`)
     - Mode `2`: use current `app_user` gateway (least-privilege test — `SELECT * FROM students` / `user_accounts` fails with `42501`)
     - Mode `3`: connect directly as a role DB account (`db_student`, `db_lecturer`, etc. + `app.current_student_id` binding for RLS testing)
     - Console commands: `\d` / `\d <table>` (columns, constraints, indexes, triggers & RLS), `\dt`, `\dv`, `\di`, `\df`, `\du`, `\dp [tbl]`, `\l`, `\run <son|bao|cong> [1..20]`, `\reset`, `\restore`, `\f <path>`, `\c`, `\h`, `\q`.

## 3. Demo Accounts (Password for all: `123456`)

| Role | Username | ID / Demo Scenario |
|---|---|---|
| `STUDENT` | `sv_son` | `202417193` (`IT-E7` Global ICT) — Passed `IT1110`, `MI1114`, `IT3230` (`20251`) + `20242`/`20252`; enrolled in `101` (`IT3292`, Mon P1-P3) & `105` (`IT2030`). |
| `STUDENT` | `sv_bao` | `202417101` (`IT-E7` Global ICT) — Terminal A for 2-terminal `FOR UPDATE` race-condition demo on section `101` (2/3 full). Missing `IT3230` (BR-02 test). |
| `STUDENT` | `sv_cong` | `202417102` (`IT-E7` Global ICT) — Terminal B for 2-terminal `FOR UPDATE` race-condition demo on section `101` (2/3 full). |
| `STUDENT` | `sv_an` | `202410001` (`IT-1` Computer Science) — Unpaid `20251` tuition debt (3,000,000 VND) for BR-15 test. |
| `STUDENT` | `sv_binh` | `202410002` (`IT-2` Computer Engineering) — Failed 10 credits in `20251` for BR-12 (`WARNING_1`) test. |
| `STUDENT` | `sv_chi`..`sv_oanh` | `202410003`..`202410012` (`IT-E7`, `IT-1`, `IT-2`) — 10 additional fictional students across `20242`, `20251`, `20252`, `20261`. |
| `LECTURER` | `gv001`..`gv007` | `GV001`..`GV007` (Nguyen Van Cuong .. Dang Van Minh) — Teach `20251` & `20261` sections. |
| `ACADEMIC_AFFAIRS` | `academic` | Semesters, sections, conflict triggers, cancel under-enrolled, lock/unlock grades, warnings. |
| `FACULTY_STAFF` | `faculty` | Courses, prerequisites, sections, schedules. |
| `FINANCE` | `finance` | Tuition rates, recalculate tuition, record payment, finance reports. |
| `ADMIN` | `admin` | User accounts, roles, immutable `audit_logs`. |

## 4. Individual 20-Query Deliverables & Submission Docs

- **Individual SQL Files (`sql/individual/`)**:
  - [sql/individual/202417193_bui_duc_son.sql](sql/individual/202417193_bui_duc_son.sql) — Bùi Đức Sơn (`202417193`)
  - [sql/individual/202417101_pham_duc_gia_bao.sql](sql/individual/202417101_pham_duc_gia_bao.sql) — Phạm Đức Gia Bảo (`202417101`)
  - [sql/individual/202417102_pham_le_cong.sql](sql/individual/202417102_pham_le_cong.sql) — Phạm Lê Công (`202417102`)
- **Report, Summary Sheet & Live-Exam Guide (`docs/`)**:
  - [docs/Phieu_Tong_Hop_Project.md](docs/Phieu_Tong_Hop_Project.md) — 1-page Project Summary Sheet (Mục 2.3)
  - [docs/Bao_Cao_Bai_Tap_Lon.md](docs/Bao_Cao_Bai_Tap_Lon.md) — 5-part Final Report draft (Mục 2.1a)
  - [docs/Huong_Dan_Luyen_The_Bien_Doi.md](docs/Huong_Dan_Luyen_The_Bien_Doi.md) — 12-minute closed-book Transformation Card Practice Guide (Mục 4)
