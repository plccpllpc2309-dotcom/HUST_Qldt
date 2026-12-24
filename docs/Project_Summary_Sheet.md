# PROJECT SUMMARY SHEET (SECTION 2.3)

**Project Title**: Academic Management Database System (HUST QLDT — Academic Management System)  
**DBMS**: PostgreSQL (`academic_mgmt`) + Java JDBC Terminal  
**Team Members**:
1. Bui Duc Son — Student ID: `202417193` (Class `IT-E7` Global ICT)
2. Pham Duc Gia Bao — Student ID: `202417101` (Class `IT-E7` Global ICT)
3. Pham Le Cong — Student ID: `202417102` (Class `IT-E7` Global ICT)

---

## 1. Database Overview

| Item | Actual Value in Database | Reference Page in PDF Report |
|---|---|---|
| Total number of tables | **18 tables** (3NF normalized, no transitive dependencies) | Pages 4–5 |
| Row counts of main tables | `registrations`: **1,637 rows**<br>`grades`: **1,637 rows**<br>`tuitions`: **833 rows**<br>`payments`: **1,381 rows**<br>`students`: **180 rows** (`15` sample + `165` bulk) \| `courses`: **24** \| `class_sections`: **109** (`audit_logs`: **5,355 rows**) | Page 5 |
| Constraints used | `PRIMARY KEY`, `FOREIGN KEY` (`ON UPDATE CASCADE` / `ON DELETE RESTRICT` & `CASCADE`), `UNIQUE`, `CHECK` (6+ expressions), `NOT NULL`, `DEFAULT`, Partial Unique Index | Pages 4–5 |
| Advanced DB components | **7 Views** (`5` `security_invoker`), **15 Functions** (`SECURITY DEFINER` gateway/showcase/RLS), **3 Stored Procedures** (`CALL`), **14 Triggers**, **12 Indexes**, **12 Roles & RLS Policies** | Pages 1–5 |
| Queries shown in Java Terminal | **5 showcase queries** (`DemoDao` via `fn_demo_*`) + **6-role login** (`db_student`..`db_admin` + RLS) + **`psql`-style SQL Console** (`\d`, `\l`, `\du`, `\dp`, `\df`, `\di`, `\run`) | Pages 1–3, 5 |

---

## 2. Summary of 20 Individual SQL Queries per Member (Section 2.2)

| Member (Student ID) | Total Basic (CB) | Basic `SELECT` | Subquery (A) | CTE (A) | View (A) | Index (A) | Function (B) | Procedure (B) | Trigger (B) | Transaction (B) | Role/Permission (B) | Backup/Restore (B) | Pages in Report |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Bui Duc Son** (`202417193`) | **10** | **7** (Q1–Q7) | ☑ Q11 | ☑ Q12 | ☑ Q13 | ☑ Q14 | ☑ Q15 | ☑ Q16 | ☑ Q17 | ☑ Q18 | ☑ Q19 | ☑ Q20 (`rooms`) | Pages 7–19 |
| **Pham Duc Gia Bao** (`202417101`) | **10** | **7** (Q1–Q7) | ☑ Q11 | ☑ Q12 | ☑ Q13 | ☑ Q14 | ☑ Q15 | ☑ Q16 | ☑ Q17 | ☑ Q18 | ☑ Q19 | ☑ Q20 (`faculties`) | Pages 20–32 |
| **Pham Le Cong** (`202417102`) | **10** | **7** (Q1–Q7) | ☑ Q11 | ☑ Q12 | ☑ Q13 | ☑ Q14 | ☑ Q15 | ☑ Q16 | ☑ Q17 | ☑ Q18 | ☑ Q19 | ☑ Q20 (`semesters`) | Pages 33–46 |

> **Cross-check note**: All page references above match the final merged 46-page English report `docs/Database_Lab_Report__en_.pdf` (including the 18-table ERD diagram and all 75 individual query screenshots) and live PostgreSQL row counts.
