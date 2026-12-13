# Academic Management System (HUST QLDT) — PostgreSQL + Java JDBC Terminal Demo

## 1. Setup PostgreSQL Database (DBeaver or `psql`)

1. Create database `academic_mgmt` as `postgres`.
2. Execute the scripts in `sql/` in exact order (in DBeaver: `Alt+X`):
   1. `sql/01_schema.sql`
   2. `sql/02_views_triggers.sql`
   3. `sql/03_indexes.sql`
   4. `sql/04_seed_data.sql`
   5. `sql/05_roles_security.sql`
3. Optional reset scripts (matching HUST Week 9–10 demo scripts):
   - `sql/06_demo_reset.sql` — quickly resets demo scenarios (section `101` back to 2/3, `sv_an` debt, `sv_binh` warning status) between test runs without dropping tables.
   - `sql/07_roles_reset.sql` — drops all project roles cleanly before re-running `05_roles_security.sql`.

## 2. Add JDBC Driver & Run in Terminal

1. Download `postgresql-42.7.x.jar` from `https://jdbc.postgresql.org/download/` and place it in `lib/`.
2. Compile and run from `academic-mgmt/`:
   ```powershell
   javac -cp "lib/*" -d bin src/*.java
   java -cp "bin;lib/*" App
   ```
   *(Optional: override DB connection via env vars `DB_URL`, `DB_USER`, `DB_PASS`; defaults are `jdbc:postgresql://localhost:5432/academic_mgmt`, `app_user`, `app123`.)*

## 3. Demo Accounts (Password for all: `123456`)

| Role | Username | ID / Demo Scenario |
|---|---|---|
| `STUDENT` | `sv_son` | `202417193` (`IT-E7` Global ICT) — Passed `IT1110`, `MI1114`, `IT3230`; enrolled in `101` (`IT3292`, Mon P1-P3) & `105` (`IT2030`). Test BR-01 (try `102`), BR-03 (try `103`), or register `104` (`IT3160`). |
| `STUDENT` | `sv_bao` | `202417101` (`IT-E7` Global ICT) — Terminal A for 2-terminal `FOR UPDATE` race-condition demo on section `101` (2/3 full). Also missing `IT3230` to test BR-02 on section `104`. |
| `STUDENT` | `sv_cong` | `202417102` (`IT-E7` Global ICT) — Terminal B for 2-terminal `FOR UPDATE` race-condition demo on section `101` (2/3 full). |
| `STUDENT` | `sv_an` | `202410001` (`IT-1` Computer Science) — Has unpaid `20251` tuition debt (3,000,000 VND). Test BR-15 (blocked from viewing `20251` grades and registering in `20261` until Finance records payment). |
| `STUDENT` | `sv_binh` | `202410002` (`IT-2` Computer Engineering) — Failed 10 credits in `20251`. Test BR-12 (`WARNING_1`, credit limit drops to 18) and BR-02 (blocked from `IT3292` because `IT1110` was failed). |
| `LECTURER` | `gv001` | `GV001` — Teaches section `101` (`IT3292`). Enter/edit grades, test locked grade block on `20251` grades (`grade_id = 1`), submit section grades. |
| `ACADEMIC_AFFAIRS` | `academic` | Create courses/semesters, open sections, test room/lecturer conflict triggers (`BR-04`), cancel under-enrolled `105` (`BR-08`), lock/unlock grades (`BR-11`), run warnings (`BR-12`) & grade distribution. |
| `FACULTY_STAFF` | `faculty` | Manage courses, prerequisites, open sections, browse sections (blocked from Academic Affairs-only grade locking & warnings). |
| `FINANCE` | `finance` | Configure rates, recalculate tuition, record payment for `sv_an` (`20251`) to unblock BR-15, view debt & finance report. |
| `ADMIN` | `admin` | Manage user accounts/roles and inspect trigger-generated `audit_logs`. |

## 4. Two-Terminal Concurrency Demo (Week 9–10 `SELECT ... FOR UPDATE`)

1. Open two terminals running `java -cp "bin;lib/*" App`.
2. Terminal A logs in as `sv_bao`, chooses `5` (Register), enters `section_id = 101`, `Pause before INSERT? = y` → pauses at `Enrolled: 2/3. Press Enter to continue...` while holding the row lock.
3. Terminal B logs in as `sv_cong`, chooses `5`, enters `section_id = 101`, `Pause before INSERT? = n` → **blocks waiting for Terminal A's `FOR UPDATE` lock**.
4. Press Enter in Terminal A → A commits (`3/3`), Terminal B immediately unblocks, counts `3/3`, rolls back, and prints `Class section is full`.
