# BÁO CÁO BÀI TẬP LỚN HỌC PHẦN CƠ SỞ DỮ LIỆU

**Đề tài**: Hệ thống Cơ sở dữ liệu Quản lý Đào tạo (HUST QLDT — Academic Management System)  
**Hệ quản trị CSDL**: PostgreSQL (`academic_mgmt`) — Ứng dụng minh họa: Java JDBC Terminal  
**Nhóm sinh viên thực hiện**:
- Bùi Đức Sơn — MSSV: `202417193` (Lớp `IT-E7` Global ICT)
- Phạm Đức Gia Bảo — MSSV: `202417101` (Lớp `IT-E7` Global ICT)
- Phạm Lê Công — MSSV: `202417102` (Lớp `IT-E7` Global ICT)

---

## PHẦN 1. MÔ TẢ BÀI TOÁN VÀ NGHIỆP VỤ THỰC TẾ

### 1.1. Bối cảnh và mục tiêu bài toán
Tại các trường đại học quy mô lớn như Đại học Bách khoa Hà Nội (hệ thống QLDT), mỗi học kỳ có hàng nghìn sinh viên, hàng trăm giảng viên và hàng nghìn lớp học phần được mở theo hình thức đào tạo tín chỉ. Việc quản lý rời rạc bằng bảng tính dễ dẫn đến trùng lịch giảng dạy, quá tải phòng học, đăng ký vượt chỉ tiêu do tranh chấp đồng thời (race condition), sai sót khi quy đổi điểm, hoặc bỏ sót điều kiện tiên quyết và công nợ học phí.

Mục tiêu của đề tài là xây dựng một **Cơ sở dữ liệu quan hệ chuẩn hóa (3NF) trên PostgreSQL** kết hợp chương trình **Java JDBC chạy trên Terminal** để quản lý khép kín vòng đời học vụ của sinh viên: từ thiết lập khung chương trình, mở lớp, đăng ký tín chỉ an toàn đồng thời, chấm và khóa điểm, tính GPA/CPA & cảnh cáo học vụ, đến quản lý học phí – thanh toán và nhật ký kiểm toán hệ thống.

### 1.2. Sáu quy trình nghiệp vụ cốt lõi
1. **Thiết lập học vụ & mở lớp (`Academic Setup`)**: Phòng Đào tạo (Academic Affairs) tạo học kỳ (`20261`), cấu hình cửa sổ thời gian đăng ký và đơn giá tín chỉ. Khoa/Viện cập nhật chương trình đào tạo (`IT-E7`, `IT-1`, `IT-2`), học phần tiên quyết, đề xuất mở lớp học phần, phân công giảng viên và phòng học, gán tiết học sao cho không trùng lịch giảng viên/phòng và chỉ tiêu lớp không vượt sức chứa phòng.
2. **Đăng ký học phần (`Course Registration`)**: Trong thời gian mở cổng đăng ký, sinh viên tra cứu lớp mở và đăng ký trực tuyến. Hệ thống kiểm tra đồng thời 5 điều kiện trong một giao dịch có khóa hàng `SELECT ... FOR UPDATE`:
   - Sinh viên không nợ học phí các kỳ trước (`total_amount > paid_amount`).
   - Không đăng ký trùng cùng một học phần trong cùng học kỳ.
   - Đã tích lũy đạt (`LOCKED` và khác điểm `F`) toàn bộ học phần tiên quyết.
   - Thời khóa biểu lớp muốn đăng ký không giao nhau về thứ/tiết với các lớp đã đăng ký trong kỳ.
   - Tổng tín chỉ trong kỳ không vượt `max_credits_allowed` (24 tín chỉ mức bình thường; 18/14/12 nếu bị cảnh cáo) và sĩ số thực tế `< max_capacity`.
   - Cuối đợt đăng ký, Phòng Đào tạo chạy thủ tục `sp_cancel_under_enrolled_sections` hủy các lớp dưới sĩ số tối thiểu (`min_capacity`) và tự động tính lại học phí cho sinh viên bị ảnh hưởng.
3. **Giảng dạy, chấm điểm & khóa điểm (`Teaching & Assessment`)**: Giảng viên xem lịch dạy, danh sách lớp (`vw_student_transcript`), nhập điểm giữa kỳ và cuối kỳ (tổng trọng số `midterm_weight + final_weight = 1.00`) rồi gửi duyệt (`SUBMITTED`). Trigger tự động tính điểm tổng kết thang 10 (làm tròn 1 chữ số thập phân), quy đổi sang điểm chữ (`A+`, `A`, `B+`, `B`, `C+`, `C`, `D+`, `D`, `F`) và thang 4.0. Phòng Đào tạo phê duyệt khóa điểm (`sp_lock_section_grades`); khi đã `LOCKED`, giảng viên không thể sửa hay xóa trừ khi Phòng Đào tạo mở khóa có ủy quyền (`app.allow_locked_grade_edit = 'true'`).
4. **Kết quả học tập & cảnh cáo học vụ (`Academic Results & Warnings`)**: Hệ thống tính GPA từng kỳ (`vw_student_gpa`) và CPA tích lũy theo điểm cao nhất mỗi học phần (`vw_student_cpa`). Hàm `fn_evaluate_academic_warnings` xét tổng số tín chỉ nợ (điểm `F` đã khóa): `<= 8` (`ACTIVE`, 24 tc), `9..16` (`WARNING_1`, 18 tc), `17..24` (`WARNING_2`, 14 tc), `> 24` (`WARNING_3`, 12 tc).
5. **Quản lý học phí & công nợ (`Tuition & Payment`)**: Học phí được tính tự động (`fn_recalculate_tuition`) bằng tổng tín chỉ đăng ký hợp lệ nhân `tuition_per_credit`. Phòng Tài chính ghi nhận phiếu thu qua thủ tục `sp_record_tuition_payment` (có kiểm tra không cho phép thanh toán vượt quá công nợ còn lại). Sinh viên còn nợ học phí của kỳ nào sẽ bị chặn xem điểm kỳ đó và bị chặn đăng ký kỳ tiếp theo.
6. **Quản trị hệ thống & nhật ký kiểm toán (`Administration & Audit`)**: Quản trị viên quản lý tài khoản, vai trò, và tra cứu bảng `audit_logs` được ghi tự động bởi trigger mỗi khi có thay đổi trên `registrations`, `grades`, `payments`, `user_accounts`, `class_sections`.

### 1.3. Ví dụ tình huống thực tế và biểu mẫu minh họa
- **Tình huống 1 — Tranh chấp suất cuối cùng (`Race Condition`)**: Lớp học phần `152001` (`section_id = 101`, môn `IT3292`) kỳ `20261` có `max_capacity = 3`, đã có 2 sinh viên đăng ký (`202410001` và `202417193`). Hai sinh viên `sv_bao` (`202417101`) và `sv_cong` (`202417102`) cùng bấm đăng ký ở hai terminal song song. Nhờ khóa dòng `SELECT ... FROM class_sections WHERE section_id = 101 FOR UPDATE OF cs`, phiên chạy trước lấy được suất thứ 3 (`3/3`), phiên chạy sau chờ commit rồi đọc lại thấy `enrolled = 3 >= 3` và nhận thông báo `"Class section is full"` mà không làm tràn chỉ tiêu lớp.
- **Tình huống 2 — Chặn do nợ học phí & điều kiện tiên quyết**: Sinh viên `sv_an` (`202410001`) tổng học phí kỳ `20251` là 4.500.000đ (6 tín chỉ × 750.000đ), mới đóng 1.500.000đ (`PARTIAL`, còn nợ 3.000.000đ) nên bị chặn xem bảng điểm kỳ `20251` và bị chặn đăng ký kỳ `20261` cho tới khi Phòng Tài chính thu đủ. Sinh viên `sv_binh` (`202410002`) trượt 10 tín chỉ kỳ `20251` nên khi chạy đánh giá cảnh cáo sẽ chuyển sang `WARNING_1` (giới hạn 18 tín chỉ) và bị chặn đăng ký `IT3292` vì chưa qua môn tiên quyết `IT1110`.
- **Biểu mẫu minh họa — Phiếu thông tin lớp học phần & Kết quả học tập**:

| Trường thông tin | Ví dụ dữ liệu thực tế trong CSDL (`academic_mgmt`) |
|---|---|
| Mã lớp / Mã học phần / Tên | `152001` (`section_id=101`) / `IT3292` / `Database Systems` (3 tín chỉ) |
| Giảng viên / Phòng / Lịch | `GV001` (`Nguyen Van Cuong`) / `B1-301` (sức chứa 60) / Thứ 2, Tiết 1–3 |
| Quy đổi điểm mẫu (`sv_son`, `IT1110`) | Giữa kỳ `8.5` (×0.4) + Cuối kỳ `9.0` (×0.6) = `8.8` → Điểm chữ `A` → Thang 4: `4.00` (`LOCKED`) |
| Biểu mẫu Công nợ (`sv_an`, `20251`) | Số tín chỉ: `6` \| Đơn giá: `750.000đ` \| Phải đóng: `4.500.000đ` \| Đã đóng: `1.500.000đ` \| Còn nợ: `3.000.000đ` (`PARTIAL`) |

---

## PHẦN 2. DANH SÁCH NGƯỜI DÙNG VÀ CHỨC NĂNG

| Nhóm người dùng (`roles.role_name`) | Tài khoản mẫu (MK: `123456`) | Chức năng chính trên hệ thống & Java Terminal |
|---|---|---|
| **1. Sinh viên (`STUDENT`)** | `sv_son`, `sv_bao`, `sv_cong`, `sv_an`, `sv_binh`, `sv_chi`..`sv_oanh` (15 tài khoản mẫu) | Xem hồ sơ cá nhân & trạng thái học vụ; xem chương trình đào tạo; tìm kiếm/phân trang lớp mở; đăng ký/rút học phần (có kiểm tra 5 điều kiện + `FOR UPDATE`); xem thời khóa biểu; xem điểm & GPA/CPA (bị chặn nếu nợ học phí); xem công nợ & lịch sử biên lai thanh toán (chỉ xem được dòng của chính mình qua PostgreSQL RLS trên `db_student`). |
| **2. Giảng viên (`LECTURER`)** | `gv001`..`gv007` (7 tài khoản mẫu) | Xem lịch giảng dạy theo học kỳ; xem danh sách sinh viên lớp phụ trách; nhập/chỉnh sửa điểm giữa kỳ – cuối kỳ cho điểm chưa khóa; gửi xác nhận bảng điểm (`DRAFT` → `SUBMITTED`, chỉ thao tác được điểm lớp mình qua RLS trên `db_lecturer`). |
| **3. Phòng Đào tạo (`ACADEMIC_AFFAIRS`)** | `academic` | Toàn quyền học vụ: CRUD học phần & tiên quyết; tạo học kỳ & điều chỉnh cửa sổ đăng ký; mở lớp, phân công giảng viên/phòng, gán lịch (trigger kiểm conflict/capacity); hủy lớp thiếu chỉ tiêu (`sp_cancel_under_enrolled_sections`); phê duyệt & khóa điểm (`LOCKED`) hoặc mở khóa có ủy quyền; chạy đánh giá cảnh cáo học vụ (`fn_evaluate_academic_warnings`); xem thống kê phân bố điểm (`vw_grade_distribution`). |
| **4. Giáo vụ Khoa/Viện (`FACULTY_STAFF`)** | `faculty` | Tìm kiếm/tạo học phần, quản lý học phần tiên quyết, đề xuất/mở lớp học phần, cập nhật phân công giảng viên/phòng/lịch học và xem báo cáo phân bố điểm (bị chặn thao tác khóa điểm, mở kỳ, hủy lớp, cảnh cáo của Phòng Đào tạo). |
| **5. Phòng Tài chính (`FINANCE`)** | `finance` | Cấu hình đơn giá học phí/tín chỉ theo học kỳ; tính lại hàng loạt học phí học kỳ; lọc danh sách công nợ chưa đóng đủ (`vw_tuition_debt`); ghi nhận thanh toán an toàn chống thu vượt nợ (`FOR UPDATE` / `sp_record_tuition_payment`); xuất báo cáo tổng thu – công nợ theo kỳ. |
| **6. Quản trị viên (`ADMIN`)** | `admin` | Xem danh sách vai trò & tài khoản; tạo tài khoản mới (mã hóa SHA-256); kích hoạt/khóa tài khoản; chuyển đổi vai trò người dùng; tra cứu nhật ký kiểm toán hệ thống (`audit_logs`) có phân trang và lọc theo tên bảng. |

---

## PHẦN 3. THIẾT KẾ CƠ SỞ DỮ LIỆU

### 3.1. Sơ đồ Thực thể – Liên kết (ERD)

```mermaid
erDiagram
    roles ||--o{ user_accounts : "phan_quyen"
    user_accounts ||--o| students : "ho_so_sv"
    user_accounts ||--o| lecturers : "ho_so_gv"
    faculties ||--o{ programs : "quan_ly"
    faculties ||--o{ lecturers : "cong_tac"
    faculties ||--o{ courses : "phu_trach"
    programs ||--o{ students : "theo_hoc"
    programs ||--o{ curricula : "khung_ctdt"
    courses ||--o{ curricula : "thuoc_ctdt"
    courses ||--o{ course_prerequisites : "mon_sau"
    courses ||--o{ course_prerequisites : "mon_tien_quyet"
    courses ||--o{ class_sections : "mo_lop"
    semesters ||--o{ class_sections : "to_chuc"
    lecturers ||--o{ class_sections : "giang_day"
    rooms ||--o{ class_sections : "xep_phong"
    class_sections ||--o{ schedules : "co_lich"
    students ||--o{ registrations : "dang_ky"
    class_sections ||--o{ registrations : "tiep_nhan"
    registrations ||--o| grades : "ket_qua"
    students ||--o{ tuitions : "hoa_don"
    semesters ||--o{ tuitions : "hoc_ky"
    tuitions ||--o{ payments : "thanh_toan"
```

### 3.2. Danh sách 18 bảng, khóa chính, khóa ngoại và ràng buộc chuẩn 3NF

CSDL `academic_mgmt` gồm **18 bảng** (đạt yêu cầu `>= 8` bảng, không chứa phụ thuộc hàm bắc cầu — bảng `registrations` chỉ lưu `student_id` và `section_id`, suy xuất `course_id` và `semester_id` qua `class_sections`):

| STT | Tên bảng | Khóa chính (PK) | Khóa ngoại (FK) | Ràng buộc toàn vẹn tiêu biểu (`UNIQUE`, `CHECK`, `DEFAULT`, `NOT NULL`) |
|---|---|---|---|---|
| 1 | `roles` | `role_id` | *(Không FK — danh mục gốc)* | `role_name UNIQUE NOT NULL` |
| 2 | `user_accounts` | `user_id` | `role_id → roles` | `username UNIQUE`, `email UNIQUE`, `is_active DEFAULT TRUE` |
| 3 | `faculties` | `faculty_id` | *(Không FK — danh mục gốc)* | `faculty_code UNIQUE NOT NULL`, `faculty_name NOT NULL` |
| 4 | `programs` | `program_id` | `faculty_id → faculties` | `program_code UNIQUE`, `CHECK (total_credits_required > 0)` |
| 5 | `students` | `student_id` | `user_id → user_accounts`, `program_id → programs` | `user_id UNIQUE`, `CHECK (gender IN ('M','F'))`, `CHECK (academic_status IN (...))`, `DEFAULT 24`, `CHECK (max_credits_allowed > 0)` |
| 6 | `lecturers` | `lecturer_id` | `user_id → user_accounts`, `faculty_id → faculties` | `user_id UNIQUE NOT NULL` |
| 7 | `courses` | `course_id` | `faculty_id → faculties` | `CHECK (credits > 0)`, `DEFAULT 0.40/0.60`, `CHECK (midterm_weight + final_weight = 1.00)` |
| 8 | `curricula` | `(program_id, course_id)` | `program_id → programs`, `course_id → courses` | `CHECK (recommended_term > 0)`, `is_mandatory DEFAULT TRUE` |
| 9 | `course_prerequisites` | `(course_id, prereq_course_id)` | `course_id → courses`, `prereq_course_id → courses` | `CHECK (course_id <> prereq_course_id)` |
| 10 | `semesters` | `semester_id` | *(Không FK — danh mục gốc)* | `CHECK (end_date > start_date)`, `CHECK (reg_end > reg_start)`, `CHECK (tuition_per_credit > 0)`, `is_current DEFAULT FALSE` |
| 11 | `rooms` | `room_id` | *(Không FK — danh mục gốc)* | `CHECK (capacity > 0)`, `building NOT NULL` |
| 12 | `class_sections` | `section_id` | `course_id → courses`, `semester_id → semesters`, `lecturer_id → lecturers`, `room_id → rooms` | `section_code UNIQUE`, `CHECK (max_capacity > 0)`, `CHECK (min_capacity <= max_capacity)`, `status DEFAULT 'OPEN'` |
| 13 | `schedules` | `schedule_id` | `section_id → class_sections` (`ON DELETE CASCADE`) | `UNIQUE (section_id, day_of_week, start_period)`, `CHECK (day_of_week BETWEEN 1 AND 7)`, `CHECK (end_period >= start_period)` |
| 14 | `registrations` | `registration_id` | `student_id → students`, `section_id → class_sections` | Partial Unique `uq_reg_student_section_active`, `status DEFAULT 'REGISTERED'`, Trigger chặn trùng học phần cùng kỳ |
| 15 | `grades` | `grade_id` | `registration_id → registrations`, `locked_by → user_accounts` | `registration_id UNIQUE`, `CHECK (midterm_score BETWEEN 0 AND 10)`, `CHECK (midterm_weight + final_weight = 1.00)`, Trigger tính điểm & khóa điểm |
| 16 | `tuitions` | `tuition_id` | `student_id → students`, `semester_id → semesters` | `UNIQUE (student_id, semester_id)`, `CHECK (total_amount >= 0)`, `CHECK (paid_amount >= 0)`, `status DEFAULT 'UNPAID'` |
| 17 | `payments` | `payment_id` | `tuition_id → tuitions`, `recorded_by → user_accounts` | `CHECK (amount > 0)`, `CHECK (payment_method IN ('CASH','BANK_TRANSFER','ONLINE'))`, `paid_at DEFAULT CURRENT_TIMESTAMP` |
| 18 | `audit_logs` | `log_id` | *(Không FK — log bất biến)* | `created_at DEFAULT CURRENT_TIMESTAMP`, ghi tự động bởi 5 trigger `trg_audit_*` |

### 3.3. Quy mô dữ liệu và cơ chế bảo vệ dữ liệu
- **Quy mô dữ liệu (`04_seed_data.sql`)**: Tạo bằng `setseed(0.42)` + `generate_series`, đạt **180 sinh viên** (`15` tài khoản mẫu + `165` bulk), **20 giảng viên** (`7` tài khoản mẫu + `13` bulk), **24 học phần**, **5 học kỳ** (`20241`, `20242`, `20251`, `20252`, `20261`), **109 lớp học phần**, **1.637 lượt đăng ký (`registrations`)**, **1.637 bản ghi điểm (`grades`)**, **833 hóa đơn học phí (`tuitions`)**, **~667 phiếu thu (`payments`)** và **> 4.200 dòng nhật ký (`audit_logs`)** — vượt xa ngưỡng tối thiểu 1.000 dòng cho bảng chính.
- **Bảo mật, phân quyền theo vai trò & Row-Level Security (`05_roles_security.sql`)**: Tài khoản khởi động `app_user` bị khóa theo nguyên tắc tối thiểu (chỉ đọc danh mục công khai và gọi hàm `SECURITY DEFINER` như `fn_authenticate_user`, `fn_demo_*`; truy vấn trực tiếp `students`, `user_accounts`, `grades`, `tuitions`, `payments`, `audit_logs` bị chặn ngay với `SQLState 42501`). Sau khi đăng nhập, Java tự động chuyển kết nối sang tài khoản PostgreSQL riêng của từng vai trò (`db_student`, `db_lecturer`, `db_academic`, `db_faculty`, `db_finance`, `db_admin`), kết hợp phân quyền mức cột (ẩn `user_accounts.password_hash`) và chính sách **Row-Level Security (`CREATE POLICY`)** trên 6 bảng nhạy cảm để cô lập dữ liệu từng sinh viên/giảng viên. Mọi truy vấn Java dùng `PreparedStatement` tham số `?`.

---

## PHẦN 4. BẢNG PHÂN CÔNG CÔNG VIỆC THÀNH VIÊN

| Thành viên (MSSV) | Phân hệ CSDL & Báo cáo phụ trách | Code Java / Spec-Kit phụ trách | Phần câu lệnh cá nhân (20 câu) |
|---|---|---|---|
| **Bùi Đức Sơn** (`202417193`) | Thiết kế `01_schema.sql` (nhóm bảng Academics & Scheduling: `faculties`, `courses`, `curricula`, `course_prerequisites`, `rooms`, `class_sections`, `schedules`); Trigger kiểm tra lịch/sức chứa; Phần 1 & Phần 3 Báo cáo; tổng hợp Slide. | `AcademicDao.java`, `Course.java`, `ClassSection.java`, Spec `spec.md` & `data-model.md`. | **20 câu (`202417193_bui_duc_son.sql`)**: 10 CB (7 SELECT + 3 DML) + 10 NC đủ 10 kỹ thuật (Backup bảng `rooms`). |
| **Phạm Đức Gia Bảo** (`202417101`) | Thiết kế `02_views_triggers.sql` (nhóm bảng `programs`, `students`, `lecturers`, `registrations`, `grades`); View GPA/CPA, hàm cảnh cáo học vụ, thủ tục khóa điểm; sinh dữ liệu `04_seed_data.sql`. | `RegistrationDao.java`, `GradeDao.java`, `GradeRecord.java`, phần Demo giao dịch `FOR UPDATE`. | **20 câu (`202417101_pham_duc_gia_bao.sql`)**: 10 CB (7 SELECT + 3 DML) + 10 NC đủ 10 kỹ thuật (Backup bảng `faculties`). |
| **Phạm Lê Công** (`202417102`) | Thiết kế `03_indexes.sql`, `05_roles_security.sql`, `06_demo_reset.sql`, `07_roles_reset.sql` (nhóm bảng `semesters`, `tuitions`, `payments`, `roles`, `user_accounts`, `audit_logs`); Audit trigger; Phiếu tổng hợp Project. | `Db.java`, `AuthDao.java`, `FinanceDao.java`, `AdminDao.java`, `DemoDao.java`, `App.java`, `traceability-matrix.md`. | **20 câu (`202417102_pham_le_cong.sql`)**: 10 CB (7 SELECT + 3 DML) + 10 NC đủ 10 kỹ thuật (Backup bảng `semesters`). |

---

## PHẦN 5. DANH SÁCH 20 CÂU LỆNH CÁ NHÂN CỦA TỪNG SINH VIÊN

*(Ghi chú nộp bài: Chạy lần lượt từng câu trong pgAdmin/DBeaver hoặc `psql`, chụp ảnh kết quả rõ ràng chèn vào ngay bên dưới mỗi câu và quay video minh chứng chạy đủ 20 câu cho mỗi thành viên.)*


### 5.1. Bùi Đức Sơn — MSSV: 202417193 (Học phần, Chương trình, Lớp & Lịch)

#### Câu 1 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê các học phần có từ 3 tín chỉ trở lên kèm tên khoa/viện quản lý, sắp xếp giảm dần theo số tín chỉ và tăng dần theo mã học phần.

```sql
SELECT c.course_id, c.course_name, c.credits, c.midterm_weight, c.final_weight, f.faculty_name
FROM   courses c
JOIN   faculties f ON f.faculty_id = c.faculty_id
WHERE  c.credits >= 3
ORDER  BY c.credits DESC, c.course_id ASC;
```

*[Chèn ảnh chụp kết quả Câu 1 tại đây]*

#### Câu 2 — `CB (SELECT)`

- **Mô tả yêu cầu**: Hiển thị khung chương trình đào tạo ngành Global ICT (IT-E7) gồm kỳ học khuyến nghị, mã học phần, tên học phần, số tín chỉ và loại bắt buộc/tự chọn.

```sql
SELECT cu.recommended_term, c.course_id, c.course_name, c.credits, cu.is_mandatory
FROM   curricula cu
JOIN   programs p ON p.program_id = cu.program_id
JOIN   courses c  ON c.course_id  = cu.course_id
WHERE  p.program_code = 'IT-E7'
ORDER  BY cu.recommended_term, c.course_id;
```

*[Chèn ảnh chụp kết quả Câu 2 tại đây]*

#### Câu 3 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê danh sách các học phần có điều kiện tiên quyết, kèm tên học phần và tên học phần tiên quyết tương ứng.

```sql
SELECT cp.course_id, c1.course_name AS mon_hoc, cp.prereq_course_id, c2.course_name AS mon_tien_quyet
FROM   course_prerequisites cp
JOIN   courses c1 ON c1.course_id = cp.course_id
JOIN   courses c2 ON c2.course_id = cp.prereq_course_id
ORDER  BY cp.course_id, cp.prereq_course_id;
```

*[Chèn ảnh chụp kết quả Câu 3 tại đây]*

#### Câu 4 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê số lượng phòng học và tổng sức chứa theo từng tòa nhà, sắp xếp theo tổng sức chứa giảm dần.

```sql
SELECT building, COUNT(*) AS so_phong, SUM(capacity) AS tong_suc_chua, MAX(capacity) AS suc_chua_lon_nhat
FROM   rooms
GROUP  BY building
ORDER  BY tong_suc_chua DESC;
```

*[Chèn ảnh chụp kết quả Câu 4 tại đây]*

#### Câu 5 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê số lượng lớp học phần đã mở theo từng học kỳ và từng trạng thái (OPEN, CLOSED, CANCELLED).

```sql
SELECT cs.semester_id, cs.status, COUNT(*) AS so_lop, SUM(cs.max_capacity) AS tong_chi_tieu
FROM   class_sections cs
GROUP  BY cs.semester_id, cs.status
ORDER  BY cs.semester_id DESC, cs.status;
```

*[Chèn ảnh chụp kết quả Câu 5 tại đây]*

#### Câu 6 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê các phòng học được sử dụng từ 3 lớp học phần trở lên trong toàn hệ thống (dùng GROUP BY và HAVING).

```sql
SELECT r.room_id, r.building, r.capacity, COUNT(cs.section_id) AS so_lop_su_dung
FROM   rooms r
JOIN   class_sections cs ON cs.room_id = r.room_id
GROUP  BY r.room_id, r.building, r.capacity
HAVING COUNT(cs.section_id) >= 3
ORDER  BY so_lop_su_dung DESC, r.room_id;
```

*[Chèn ảnh chụp kết quả Câu 6 tại đây]*

#### Câu 7 — `CB (SELECT)`

- **Mô tả yêu cầu**: Xem thời khóa biểu chi tiết các lớp đang mở (OPEN) trong học kỳ 20261 gồm mã lớp, mã học phần, thứ, tiết học, phòng học và giảng viên phụ trách.

```sql
SELECT cs.section_id, cs.section_code, cs.course_id, c.course_name,
       sc.day_of_week, sc.start_period, sc.end_period, cs.room_id, u.full_name AS giang_vien
FROM   class_sections cs
JOIN   courses c          ON c.course_id   = cs.course_id
JOIN   schedules sc       ON sc.section_id = cs.section_id
LEFT JOIN lecturers l     ON l.lecturer_id = cs.lecturer_id
LEFT JOIN user_accounts u ON u.user_id     = l.user_id
WHERE  cs.semester_id = '20261'
  AND  cs.status = 'OPEN'
ORDER  BY sc.day_of_week, sc.start_period, cs.section_id;
```

*[Chèn ảnh chụp kết quả Câu 7 tại đây]*

#### Câu 8 — `CB (INSERT)`

- **Mô tả yêu cầu**: Thêm một học phần mới thử nghiệm ('IT9991' - Cloud Foundations, 3 tín chỉ, tỷ trọng 0.40/0.60) vào bảng courses.

```sql
INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight)
VALUES ('IT9991', 'Cloud Foundations', 1, 3, 0.40, 0.60);
```

*[Chèn ảnh chụp kết quả Câu 8 tại đây]*

#### Câu 9 — `CB (UPDATE)`

- **Mô tả yêu cầu**: Cập nhật số tín chỉ của học phần 'IT9991' từ 3 lên 4 tín chỉ và đổi tỷ trọng điểm thành 0.30/0.70.

```sql
UPDATE courses
SET    credits = 4, midterm_weight = 0.30, final_weight = 0.70
WHERE  course_id = 'IT9991';
```

*[Chèn ảnh chụp kết quả Câu 9 tại đây]*

#### Câu 10 — `CB (DELETE)`

- **Mô tả yêu cầu**: Xóa học phần thử nghiệm 'IT9991' vừa tạo khỏi bảng courses để giữ nguyên dữ liệu chuẩn.

```sql
DELETE FROM courses
WHERE  course_id = 'IT9991';

--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
```

*[Chèn ảnh chụp kết quả Câu 10 tại đây]*

#### Câu 11 — `NC - Truy vấn lồng (Subquery) [Nhóm A]`

- **Mô tả yêu cầu**: Tìm các phòng học có sức chứa lớn hơn sức chứa trung bình của tất cả các phòng trong hệ thống.

```sql
SELECT room_id, building, capacity
FROM   rooms
WHERE  capacity > (SELECT AVG(capacity) FROM rooms)
ORDER  BY capacity DESC, room_id;
```

*[Chèn ảnh chụp kết quả Câu 11 tại đây]*

#### Câu 12 — `NC - CTE (WITH) [Nhóm A]`

- **Mô tả yêu cầu**: Dùng CTE tính số sinh viên đang đăng ký trên mỗi lớp học phần kỳ 20261 và lọc ra các lớp còn chỗ trống kèm tỷ lệ lấp đầy (%).

```sql
WITH section_fill AS (
    SELECT cs.section_id, cs.section_code, cs.course_id, cs.max_capacity,
           COUNT(r.registration_id) FILTER (WHERE r.status = 'REGISTERED') AS enrolled
    FROM   class_sections cs
    LEFT JOIN registrations r ON r.section_id = cs.section_id
    WHERE  cs.semester_id = '20261' AND cs.status = 'OPEN'
    GROUP  BY cs.section_id, cs.section_code, cs.course_id, cs.max_capacity
)
SELECT section_id, section_code, course_id, enrolled, max_capacity,
       (max_capacity - enrolled) AS cho_trong,
       ROUND(enrolled * 100.0 / max_capacity, 1) AS ty_le_lap_day
FROM   section_fill
WHERE  enrolled < max_capacity
ORDER  BY ty_le_lap_day DESC, section_id;
```

*[Chèn ảnh chụp kết quả Câu 12 tại đây]*

#### Câu 13 — `NC - View [Nhóm A]`

- **Mô tả yêu cầu**: Tạo view vw_son_curriculum_summary tổng hợp số môn học và tổng số tín chỉ bắt buộc/tự chọn theo từng chương trình đào tạo, rồi truy vấn kiểm tra view.

```sql
CREATE OR REPLACE VIEW vw_son_curriculum_summary AS
SELECT p.program_code, p.program_name,
       COUNT(cu.course_id) AS so_mon,
       COALESCE(SUM(CASE WHEN cu.is_mandatory THEN c.credits ELSE 0 END), 0) AS tin_chi_bat_buoc,
       COALESCE(SUM(CASE WHEN NOT cu.is_mandatory THEN c.credits ELSE 0 END), 0) AS tin_chi_tu_chon
FROM   programs p
LEFT JOIN curricula cu ON cu.program_id = p.program_id
LEFT JOIN courses c    ON c.course_id   = cu.course_id
GROUP  BY p.program_code, p.program_name;

SELECT * FROM vw_son_curriculum_summary ORDER BY program_code;
```

*[Chèn ảnh chụp kết quả Câu 13 tại đây]*

#### Câu 14 — `NC - Index [Nhóm A]`

- **Mô tả yêu cầu**: Tạo composite index idx_son_schedules_day_period trên bảng schedules(day_of_week, start_period, end_period), kiểm tra trong pg_indexes và phân tích bằng EXPLAIN ANALYZE.

```sql
CREATE INDEX IF NOT EXISTS idx_son_schedules_day_period
    ON schedules (day_of_week, start_period, end_period);

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'schedules' AND indexname = 'idx_son_schedules_day_period';

EXPLAIN ANALYZE
SELECT section_id, day_of_week, start_period, end_period
FROM   schedules
WHERE  day_of_week = 1 AND start_period BETWEEN 1 AND 3;
```

*[Chèn ảnh chụp kết quả Câu 14 tại đây]*

#### Câu 15 — `NC - Function [Nhóm B]`

- **Mô tả yêu cầu**: Viết hàm fn_son_count_open_sections_by_course(p_course_id, p_semester_id) trả về số lớp đang OPEN của học phần trong học kỳ chỉ định và gọi kiểm tra.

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

SELECT fn_son_count_open_sections_by_course('IT3292', '20261') AS so_lop_it3292_mo;
```

*[Chèn ảnh chụp kết quả Câu 15 tại đây]*

#### Câu 16 — `NC - Procedure [Nhóm B]`

- **Mô tả yêu cầu**: Viết stored procedure sp_son_update_section_capacity(p_section_id, p_new_max_cap) cập nhật chỉ tiêu lớp (có kiểm tra sức chứa phòng), gọi bằng CALL và kiểm tra kết quả.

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

*[Chèn ảnh chụp kết quả Câu 16 tại đây]*

#### Câu 17 — `NC - Trigger [Nhóm B]`

- **Mô tả yêu cầu**: Tạo trigger trg_son_check_prereq_cycle trên bảng course_prerequisites ngăn chặn chèn chu trình tiên quyết trực tiếp hai chiều (A yêu cầu B khi B đã yêu cầu A) và chạy khối lệnh minh chứng trigger kích hoạt.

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

*[Chèn ảnh chụp kết quả Câu 17 tại đây]*

#### Câu 18 — `NC - Transaction [Nhóm B]`

- **Mô tả yêu cầu**: Thực hiện giao dịch thêm phòng học mới và hủy bằng ROLLBACK, đồng thời minh họa kiểm tra điều kiện trong khối DO dùng RAISE EXCEPTION khi sức chứa không hợp lệ.

```sql
BEGIN;
INSERT INTO rooms (room_id, building, capacity) VALUES ('C7-999', 'C7', 35);
SELECT room_id, capacity FROM rooms WHERE room_id = 'C7-999';
ROLLBACK;

DO $$
DECLARE
    v_cap INT := 5;
BEGIN
    IF v_cap < 15 THEN
        RAISE EXCEPTION 'Transaction aborted: room capacity (%) below minimum 15', v_cap;
    END IF;
    INSERT INTO rooms (room_id, building, capacity) VALUES ('C7-999', 'C7', v_cap);
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT room_id FROM rooms WHERE room_id = 'C7-999';
```

*[Chèn ảnh chụp kết quả Câu 18 tại đây]*

#### Câu 19 — `NC - Role/Permission [Nhóm B]`

- **Mô tả yêu cầu**: Tạo role role_son_scheduler, cấp quyền SELECT trên courses, rooms và INSERT/UPDATE trên schedules, sau đó thu hồi INSERT và kiểm tra lại trong information_schema.role_table_grants.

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

*[Chèn ảnh chụp kết quả Câu 19 tại đây]*

#### Câu 20 — `NC - Backup/Restore [Nhóm B]`

- **Mô tả yêu cầu**: Sao lưu bảng danh mục không khóa ngoại 'rooms' từ CSDL academic_mgmt ra file rooms_backup.sql, khôi phục vào CSDL rỗng 'kiemtra' và đối chiếu COUNT(*).

```sql
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t rooms -f rooms_backup.sql
--   psql -U postgres -d kiemtra -f rooms_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS rooms_restored FROM rooms;"
SELECT COUNT(*) AS rooms_source_count FROM rooms;
```

*[Chèn ảnh chụp kết quả Câu 20 tại đây]*


### 5.2. Phạm Đức Gia Bảo — MSSV: 202417101 (Sinh viên, Giảng viên, Đăng ký & Điểm)

#### Câu 1 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê danh sách sinh viên khóa K69 thuộc ngành Global ICT (IT-E7), gồm MSSV, họ tên, ngày sinh, giới tính và trạng thái học vụ.

```sql
SELECT s.student_id, u.full_name, s.dob, s.gender, s.academic_status, p.program_code
FROM   students s
JOIN   user_accounts u ON u.user_id    = s.user_id
JOIN   programs p      ON p.program_id = s.program_id
WHERE  s.cohort = 'K69'
  AND  p.program_code = 'IT-E7'
ORDER  BY s.student_id;
```

*[Chèn ảnh chụp kết quả Câu 1 tại đây]*

#### Câu 2 — `CB (SELECT)`

- **Mô tả yêu cầu**: Đếm số lượng sinh viên đang theo học theo từng chương trình đào tạo và từng khóa (cohort).

```sql
SELECT p.program_code, p.program_name, s.cohort, COUNT(*) AS so_sinh_vien
FROM   students s
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY p.program_code, p.program_name, s.cohort
ORDER  BY p.program_code, s.cohort;
```

*[Chèn ảnh chụp kết quả Câu 2 tại đây]*

#### Câu 3 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê các lượt đăng ký học phần còn hiệu lực (REGISTERED) trong học kỳ 20261 kèm tên sinh viên, mã lớp và mã học phần.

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

*[Chèn ảnh chụp kết quả Câu 3 tại đây]*

#### Câu 4 — `CB (SELECT)`

- **Mô tả yêu cầu**: Tính điểm trung bình tổng kết (thang 10) và số sinh viên đạt điểm A hoặc A+ của từng học phần trong học kỳ 20241.

```sql
SELECT cs.course_id, c.course_name,
       COUNT(*) AS so_sv_co_diem,
       ROUND(AVG(g.total_score), 2) AS diem_tb,
       COUNT(*) FILTER (WHERE g.letter_grade IN ('A', 'A+')) AS so_diem_a
FROM   grades g
JOIN   registrations r   ON r.registration_id = g.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   courses c         ON c.course_id       = cs.course_id
WHERE  cs.semester_id = '20241'
  AND  g.status = 'LOCKED'
GROUP  BY cs.course_id, c.course_name
ORDER  BY diem_tb DESC;
```

*[Chèn ảnh chụp kết quả Câu 4 tại đây]*

#### Câu 5 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê các giảng viên có từ 2 lớp học phần trở lên được phân công giảng dạy (dùng GROUP BY và HAVING).

```sql
SELECT l.lecturer_id, u.full_name, l.title, f.faculty_code, COUNT(cs.section_id) AS so_lop_day
FROM   lecturers l
JOIN   user_accounts u   ON u.user_id    = l.user_id
JOIN   faculties f       ON f.faculty_id = l.faculty_id
JOIN   class_sections cs ON cs.lecturer_id = l.lecturer_id
GROUP  BY l.lecturer_id, u.full_name, l.title, f.faculty_code
HAVING COUNT(cs.section_id) >= 2
ORDER  BY so_lop_day DESC, l.lecturer_id;
```

*[Chèn ảnh chụp kết quả Câu 5 tại đây]*

#### Câu 6 — `CB (SELECT)`

- **Mô tả yêu cầu**: Tìm top 10 sinh viên có điểm tổng kết cao nhất ở học phần 'IT3292' trong các học kỳ đã khóa điểm.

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

*[Chèn ảnh chụp kết quả Câu 6 tại đây]*

#### Câu 7 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê tổng số tín chỉ đang đăng ký của từng sinh viên trong học kỳ 20261 và chỉ hiển thị những sinh viên đăng ký từ 3 tín chỉ trở lên.

```sql
SELECT r.student_id, u.full_name, SUM(c.credits) AS tong_tin_chi, COUNT(*) AS so_mon
FROM   registrations r
JOIN   class_sections cs ON cs.section_id = r.section_id
JOIN   courses c         ON c.course_id   = cs.course_id
JOIN   students s        ON s.student_id  = r.student_id
JOIN   user_accounts u   ON u.user_id     = s.user_id
WHERE  cs.semester_id = '20261'
  AND  r.status = 'REGISTERED'
GROUP  BY r.student_id, u.full_name
HAVING SUM(c.credits) >= 3
ORDER  BY tong_tin_chi DESC, r.student_id
LIMIT  30;
```

*[Chèn ảnh chụp kết quả Câu 7 tại đây]*

#### Câu 8 — `CB (INSERT)`

- **Mô tả yêu cầu**: Ghi nhận một lượt đăng ký thử nghiệm cho sinh viên '202417102' vào lớp mở '104' hoặc '102' (chọn lớp 106 - IT3283 trong học kỳ 20261).

```sql
INSERT INTO registrations (student_id, section_id, status)
VALUES ('202417102', 106, 'REGISTERED');
```

*[Chèn ảnh chụp kết quả Câu 8 tại đây]*

#### Câu 9 — `CB (UPDATE)`

- **Mô tả yêu cầu**: Cập nhật trạng thái lượt đăng ký thử nghiệm của sinh viên '202417102' ở lớp 106 sang 'DROPPED'.

```sql
UPDATE registrations
SET    status = 'DROPPED'
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'REGISTERED';
```

*[Chèn ảnh chụp kết quả Câu 9 tại đây]*

#### Câu 10 — `CB (DELETE)`

- **Mô tả yêu cầu**: Xóa bản ghi đăng ký thử nghiệm của sinh viên '202417102' ở lớp 106 (đã DROPPED) khỏi bảng registrations.

```sql
DELETE FROM registrations
WHERE  student_id = '202417102' AND section_id = 106 AND status = 'DROPPED';

--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
```

*[Chèn ảnh chụp kết quả Câu 10 tại đây]*

#### Câu 11 — `NC - Truy vấn lồng (Subquery) [Nhóm A]`

- **Mô tả yêu cầu**: Tìm danh sách các sinh viên chưa đăng ký bất kỳ lớp học phần nào trong học kỳ 20261.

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

*[Chèn ảnh chụp kết quả Câu 11 tại đây]*

#### Câu 12 — `NC - CTE (WITH) [Nhóm A]`

- **Mô tả yêu cầu**: Dùng CTE tính GPA học kỳ 20241 của từng sinh viên và liệt kê top 15 sinh viên có GPA cao nhất từ 3.20 trở lên.

```sql
WITH gpa_20241 AS (
    SELECT r.student_id,
           SUM(c.credits) AS tong_tin_chi,
           ROUND(SUM(g.grade_point * c.credits) / NULLIF(SUM(c.credits), 0), 2) AS gpa
    FROM   registrations r
    JOIN   class_sections cs ON cs.section_id     = r.section_id
    JOIN   courses c         ON c.course_id       = cs.course_id
    JOIN   grades g          ON g.registration_id = r.registration_id
    WHERE  cs.semester_id = '20241'
      AND  r.status = 'REGISTERED'
      AND  g.status = 'LOCKED'
      AND  g.grade_point IS NOT NULL
    GROUP  BY r.student_id
)
SELECT t.student_id, u.full_name, t.tong_tin_chi, t.gpa
FROM   gpa_20241 t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.gpa >= 3.20
ORDER  BY t.gpa DESC, t.student_id
LIMIT  15;
```

*[Chèn ảnh chụp kết quả Câu 12 tại đây]*

#### Câu 13 — `NC - View [Nhóm A]`

- **Mô tả yêu cầu**: Tạo view vw_bao_student_debt_credits liệt kê số tín chỉ đang nợ (điểm F đã khóa) của từng sinh viên, rồi truy vấn những sinh viên có nợ tín chỉ.

```sql
CREATE OR REPLACE VIEW vw_bao_student_debt_credits AS
SELECT s.student_id,
       u.full_name,
       p.program_code,
       COALESCE(SUM(c.credits), 0)::INT AS tin_chi_no
FROM   students s
JOIN   user_accounts u      ON u.user_id    = s.user_id
JOIN   programs p           ON p.program_id = s.program_id
LEFT JOIN registrations r   ON r.student_id = s.student_id AND r.status = 'REGISTERED'
LEFT JOIN grades g          ON g.registration_id = r.registration_id AND g.status = 'LOCKED' AND g.letter_grade = 'F'
LEFT JOIN class_sections cs ON cs.section_id = r.section_id AND g.grade_id IS NOT NULL
LEFT JOIN courses c         ON c.course_id   = cs.course_id
GROUP  BY s.student_id, u.full_name, p.program_code;

SELECT * FROM vw_bao_student_debt_credits WHERE tin_chi_no > 0 ORDER BY tin_chi_no DESC, student_id LIMIT 20;
```

*[Chèn ảnh chụp kết quả Câu 13 tại đây]*

#### Câu 14 — `NC - Index [Nhóm A]`

- **Mô tả yêu cầu**: Tạo partial index idx_bao_grades_locked_letter trên bảng grades(letter_grade) WHERE status = 'LOCKED', kiểm tra trong pg_indexes và đo kế hoạch thực thi bằng EXPLAIN ANALYZE.

```sql
CREATE INDEX IF NOT EXISTS idx_bao_grades_locked_letter
    ON grades (letter_grade)
    WHERE status = 'LOCKED';

SELECT indexname, indexdef
FROM   pg_indexes
WHERE  tablename = 'grades' AND indexname = 'idx_bao_grades_locked_letter';

EXPLAIN ANALYZE
SELECT COUNT(*) FROM grades WHERE status = 'LOCKED' AND letter_grade = 'F';
```

*[Chèn ảnh chụp kết quả Câu 14 tại đây]*

#### Câu 15 — `NC - Function [Nhóm B]`

- **Mô tả yêu cầu**: Viết hàm fn_bao_get_student_cpa(p_student_id) nhận MSSV làm tham số, trả về điểm CPA tích lũy hiện tại của sinh viên đó và gọi kiểm tra.

```sql
CREATE OR REPLACE FUNCTION fn_bao_get_student_cpa(p_student_id VARCHAR)
RETURNS NUMERIC(3,2) AS $$
DECLARE
    v_cpa NUMERIC(3,2);
BEGIN
    SELECT cpa INTO v_cpa
    FROM   vw_student_cpa
    WHERE  student_id = p_student_id;
    RETURN COALESCE(v_cpa, 0.00);
END;
$$ LANGUAGE plpgsql;

SELECT s.student_id, fn_bao_get_student_cpa(s.student_id) AS cpa_hien_tai
FROM   students s
WHERE  s.student_id IN ('202417193', '202417101', '202417102', '202410002')
ORDER  BY s.student_id;
```

*[Chèn ảnh chụp kết quả Câu 15 tại đây]*

#### Câu 16 — `NC - Procedure [Nhóm B]`

- **Mô tả yêu cầu**: Viết stored procedure sp_bao_update_student_credit_limit(p_student_id, p_new_limit) cập nhật giới hạn tín chỉ đăng ký cho sinh viên (kiểm tra trong khoảng 12..28), gọi bằng CALL và kiểm tra kết quả rồi khôi phục.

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

*[Chèn ảnh chụp kết quả Câu 16 tại đây]*

#### Câu 17 — `NC - Trigger [Nhóm B]`

- **Mô tả yêu cầu**: Tạo trigger trg_bao_prevent_dismissed_reg trên registrations chặn sinh viên có academic_status = 'DISMISSED' đăng ký lớp mới và chạy khối lệnh minh họa trigger kích hoạt.

```sql
CREATE OR REPLACE FUNCTION fn_bao_check_student_active_reg()
RETURNS TRIGGER AS $$
DECLARE
    v_status VARCHAR(20);
BEGIN
    SELECT academic_status INTO v_status
    FROM   students
    WHERE  student_id = NEW.student_id;

    IF v_status = 'DISMISSED' THEN
        RAISE EXCEPTION 'Student % is DISMISSED and cannot register for classes', NEW.student_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_bao_prevent_dismissed_reg ON registrations;
CREATE TRIGGER trg_bao_prevent_dismissed_reg
BEFORE INSERT ON registrations
FOR EACH ROW
WHEN (NEW.status = 'REGISTERED')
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

*[Chèn ảnh chụp kết quả Câu 17 tại đây]*

#### Câu 18 — `NC - Transaction [Nhóm B]`

- **Mô tả yêu cầu**: Viết giao dịch cập nhật điểm nháp và hủy bằng ROLLBACK, đồng thời minh họa kiểm tra điều kiện trong khối DO dùng RAISE EXCEPTION khi điểm vượt thang 10.

```sql
BEGIN;
UPDATE grades SET final_score = 9.0 WHERE registration_id = 13;
SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;
ROLLBACK;

DO $$
DECLARE
    v_score NUMERIC := 11.5;
BEGIN
    IF v_score < 0 OR v_score > 10 THEN
        RAISE EXCEPTION 'Transaction aborted: score (%) out of valid range [0, 10]', v_score;
    END IF;
    UPDATE grades SET final_score = v_score WHERE registration_id = 13;
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT registration_id, midterm_score, final_score, total_score FROM grades WHERE registration_id = 13;
```

*[Chèn ảnh chụp kết quả Câu 18 tại đây]*

#### Câu 19 — `NC - Role/Permission [Nhóm B]`

- **Mô tả yêu cầu**: Tạo role role_bao_grader, cấp quyền SELECT trên vw_student_transcript và grades, cấp quyền UPDATE trên các cột điểm thành phần của grades và tạm cấp DELETE trên grades rồi thu hồi quyền DELETE, sau đó kiểm tra lại bằng information_schema.role_table_grants và information_schema.column_privileges.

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

*[Chèn ảnh chụp kết quả Câu 19 tại đây]*

#### Câu 20 — `NC - Backup/Restore [Nhóm B]`

- **Mô tả yêu cầu**: Sao lưu bảng danh mục không khóa ngoại 'faculties' từ CSDL academic_mgmt ra file faculties_backup.sql, khôi phục vào CSDL rỗng 'kiemtra' và kiểm tra lại số dòng.

```sql
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t faculties -f faculties_backup.sql
--   psql -U postgres -d kiemtra -f faculties_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS faculties_restored FROM faculties;"
SELECT COUNT(*) AS faculties_source_count FROM faculties;
```

*[Chèn ảnh chụp kết quả Câu 20 tại đây]*


### 5.3. Phạm Lê Công — MSSV: 202417102 (Học kỳ, Học phí, Thanh toán, Tài khoản & Audit)

#### Câu 1 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê các hóa đơn học phí còn nợ (status IN ('UNPAID', 'PARTIAL')) trong học kỳ 20251 kèm họ tên sinh viên và số tiền còn thiếu, sắp xếp giảm dần theo số nợ.

```sql
SELECT t.tuition_id, t.student_id, u.full_name, t.total_credits,
       t.total_amount, t.paid_amount, (t.total_amount - t.paid_amount) AS con_no, t.status
FROM   tuitions t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  t.semester_id = '20251'
  AND  t.status IN ('UNPAID', 'PARTIAL')
ORDER  BY con_no DESC, t.student_id;
```

*[Chèn ảnh chụp kết quả Câu 1 tại đây]*

#### Câu 2 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê tổng số tiền học phí phải thu, đã thu và còn nợ theo từng học kỳ.

```sql
SELECT t.semester_id,
       COUNT(*) AS so_hoa_don,
       SUM(t.total_amount) AS tong_phai_thu,
       SUM(t.paid_amount)  AS tong_da_thu,
       SUM(t.total_amount - t.paid_amount) AS tong_con_no
FROM   tuitions t
GROUP  BY t.semester_id
ORDER  BY t.semester_id DESC;
```

*[Chèn ảnh chụp kết quả Câu 2 tại đây]*

#### Câu 3 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê số lượng giao dịch và tổng số tiền thanh toán theo từng phương thức (CASH, BANK_TRANSFER, ONLINE).

```sql
SELECT p.payment_method, COUNT(*) AS so_giao_dich, SUM(p.amount) AS tong_tien, ROUND(AVG(p.amount), 0) AS tb_giao_dich
FROM   payments p
GROUP  BY p.payment_method
ORDER  BY tong_tien DESC;
```

*[Chèn ảnh chụp kết quả Câu 3 tại đây]*

#### Câu 4 — `CB (SELECT)`

- **Mô tả yêu cầu**: Liệt kê danh sách các học kỳ trong hệ thống kèm đơn giá mỗi tín chỉ và độ dài kỳ học (số ngày).

```sql
SELECT semester_id, semester_name, start_date, end_date,
       (end_date - start_date) AS so_ngay,
       tuition_per_credit, is_current
FROM   semesters
ORDER  BY semester_id DESC;
```

*[Chèn ảnh chụp kết quả Câu 4 tại đây]*

#### Câu 5 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê số lượng tài khoản người dùng đang hoạt động (is_active = TRUE) theo từng vai trò (role_name).

```sql
SELECT r.role_name, COUNT(u.user_id) AS so_tai_khoan
FROM   roles r
LEFT JOIN user_accounts u ON u.role_id = r.role_id AND u.is_active = TRUE
GROUP  BY r.role_name
ORDER  BY so_tai_khoan DESC, r.role_name;
```

*[Chèn ảnh chụp kết quả Câu 5 tại đây]*

#### Câu 6 — `CB (SELECT)`

- **Mô tả yêu cầu**: Thống kê số lượng bản ghi nhật ký kiểm toán (audit_logs) theo từng bảng và hành động (INSERT/UPDATE/DELETE), chỉ giữ những nhóm có từ 10 bản ghi trở lên (HAVING).

```sql
SELECT table_name, action, COUNT(*) AS so_ban_ghi
FROM   audit_logs
GROUP  BY table_name, action
HAVING COUNT(*) >= 10
ORDER  BY so_ban_ghi DESC;
```

*[Chèn ảnh chụp kết quả Câu 6 tại đây]*

#### Câu 7 — `CB (SELECT)`

- **Mô tả yêu cầu**: Hiển thị 20 giao dịch thanh toán học phí có giá trị lớn nhất kèm tên sinh viên, học kỳ và người thu ngân ghi nhận.

```sql
SELECT p.payment_id, t.semester_id, t.student_id, u_sv.full_name AS sinh_vien,
       p.amount, p.payment_method, p.paid_at, u_staff.full_name AS nguoi_thu
FROM   payments p
JOIN   tuitions t            ON t.tuition_id = p.tuition_id
JOIN   students s            ON s.student_id = t.student_id
JOIN   user_accounts u_sv    ON u_sv.user_id = s.user_id
LEFT JOIN user_accounts u_staff ON u_staff.user_id = p.recorded_by
ORDER  BY p.amount DESC, p.payment_id DESC
LIMIT  20;
```

*[Chèn ảnh chụp kết quả Câu 7 tại đây]*

#### Câu 8 — `CB (INSERT)`

- **Mô tả yêu cầu**: Thêm một tài khoản thử nghiệm 'staff_temp' thuộc vai trò FINANCE (role_id = 5) vào bảng user_accounts.

```sql
INSERT INTO user_accounts (username, password_hash, full_name, email, role_id, is_active)
VALUES ('staff_temp', encode(sha256('123456'::bytea), 'hex'), 'Nguyen Van Tam', 'tam.nv@hust.edu.vn', 5, TRUE);
```

*[Chèn ảnh chụp kết quả Câu 8 tại đây]*

#### Câu 9 — `CB (UPDATE)`

- **Mô tả yêu cầu**: Khóa tạm thời tài khoản thử nghiệm 'staff_temp' bằng cách đặt is_active = FALSE.

```sql
UPDATE user_accounts
SET    is_active = FALSE
WHERE  username = 'staff_temp';
```

*[Chèn ảnh chụp kết quả Câu 9 tại đây]*

#### Câu 10 — `CB (DELETE)`

- **Mô tả yêu cầu**: Xóa tài khoản thử nghiệm 'staff_temp' khỏi bảng user_accounts.

```sql
DELETE FROM user_accounts
WHERE  username = 'staff_temp';

--  PHẦN 2 — 10 CÂU NÂNG CAO (NC — Đủ 10 kỹ thuật)
```

*[Chèn ảnh chụp kết quả Câu 10 tại đây]*

#### Câu 11 — `NC - Truy vấn lồng (Subquery) [Nhóm A]`

- **Mô tả yêu cầu**: Tìm các hóa đơn học phí có tổng số tiền phải đóng cao hơn mức học phí trung bình của học kỳ 20241.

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

*[Chèn ảnh chụp kết quả Câu 11 tại đây]*

#### Câu 12 — `NC - CTE (WITH) [Nhóm A]`

- **Mô tả yêu cầu**: Dùng CTE tổng hợp công nợ lũy kế qua tất cả các học kỳ của từng sinh viên và liệt kê những sinh viên có tổng nợ lớn hơn 0.

```sql
WITH debt_by_student AS (
    SELECT t.student_id,
           SUM(t.total_amount) AS tong_phai_dong,
           SUM(t.paid_amount)  AS tong_da_dong,
           SUM(t.total_amount - t.paid_amount) AS tong_no
    FROM   tuitions t
    GROUP  BY t.student_id
)
SELECT d.student_id, u.full_name, d.tong_phai_dong, d.tong_da_dong, d.tong_no
FROM   debt_by_student d
JOIN   students s      ON s.student_id = d.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id
WHERE  d.tong_no > 0
ORDER  BY d.tong_no DESC, d.student_id
LIMIT  20;
```

*[Chèn ảnh chụp kết quả Câu 12 tại đây]*

#### Câu 13 — `NC - View [Nhóm A]`

- **Mô tả yêu cầu**: Tạo view vw_cong_finance_by_program thống kê tổng thu và tổng nợ học phí theo từng chương trình đào tạo và học kỳ, rồi truy vấn kiểm tra view.

```sql
CREATE OR REPLACE VIEW vw_cong_finance_by_program AS
SELECT t.semester_id,
       p.program_code,
       p.program_name,
       COUNT(*) AS so_sinh_vien,
       SUM(t.total_amount) AS tong_phai_thu,
       SUM(t.paid_amount)  AS tong_da_thu,
       SUM(t.total_amount - t.paid_amount) AS tong_con_no
FROM   tuitions t
JOIN   students s ON s.student_id = t.student_id
JOIN   programs p ON p.program_id = s.program_id
GROUP  BY t.semester_id, p.program_code, p.program_name;

SELECT * FROM vw_cong_finance_by_program WHERE semester_id = '20241' ORDER BY program_code;
```

*[Chèn ảnh chụp kết quả Câu 13 tại đây]*

#### Câu 14 — `NC - Index [Nhóm A]`

- **Mô tả yêu cầu**: Tạo partial index idx_cong_tuitions_unpaid trên bảng tuitions(semester_id, student_id) WHERE status IN ('UNPAID', 'PARTIAL'), kiểm tra pg_indexes và chạy EXPLAIN ANALYZE.

```sql
CREATE INDEX IF NOT EXISTS idx_cong_tuitions_unpaid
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

*[Chèn ảnh chụp kết quả Câu 14 tại đây]*

#### Câu 15 — `NC - Function [Nhóm B]`

- **Mô tả yêu cầu**: Viết hàm fn_cong_student_total_debt(p_student_id) nhận MSSV làm tham số, trả về tổng số tiền học phí còn nợ trên tất cả các học kỳ và gọi kiểm tra.

```sql
CREATE OR REPLACE FUNCTION fn_cong_student_total_debt(p_student_id VARCHAR)
RETURNS BIGINT AS $$
DECLARE
    v_debt BIGINT;
BEGIN
    SELECT COALESCE(SUM(total_amount - paid_amount), 0)::BIGINT INTO v_debt
    FROM   tuitions
    WHERE  student_id = p_student_id;
    RETURN v_debt;
END;
$$ LANGUAGE plpgsql;

SELECT student_id, fn_cong_student_total_debt(student_id) AS tong_no_vnd
FROM   students
WHERE  student_id IN ('202417193', '202410001')
ORDER  BY student_id;
```

*[Chèn ảnh chụp kết quả Câu 15 tại đây]*

#### Câu 16 — `NC - Procedure [Nhóm B]`

- **Mô tả yêu cầu**: Viết stored procedure sp_cong_extend_reg_window(p_semester_id, p_extra_days) gia hạn ngày kết thúc đăng ký học phần thêm số ngày chỉ định, gọi bằng CALL và kiểm tra lại rồi khôi phục giá trị gốc.

```sql
CREATE OR REPLACE PROCEDURE sp_cong_extend_reg_window(
    p_semester_id VARCHAR,
    p_extra_days  INT
)
LANGUAGE plpgsql AS $$
BEGIN
    UPDATE semesters
    SET    reg_end = reg_end + (p_extra_days || ' days')::INTERVAL
    WHERE  semester_id = p_semester_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Semester % not found', p_semester_id;
    END IF;
END;
$$;

CALL sp_cong_extend_reg_window('20261', 7);
SELECT semester_id, reg_start, reg_end FROM semesters WHERE semester_id = '20261';
CALL sp_cong_extend_reg_window('20261', -7);
```

*[Chèn ảnh chụp kết quả Câu 16 tại đây]*

#### Câu 17 — `NC - Trigger [Nhóm B]`

- **Mô tả yêu cầu**: Tạo trigger trg_cong_check_payment_limit trên bảng payments kiểm tra tự động không cho phép tổng thanh toán vượt quá công nợ còn lại ngay ở tầng trigger và chạy khối lệnh minh chứng.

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

*[Chèn ảnh chụp kết quả Câu 17 tại đây]*

#### Câu 18 — `NC - Transaction [Nhóm B]`

- **Mô tả yêu cầu**: Viết giao dịch thử ghi nhận thanh toán và hủy bằng ROLLBACK, đồng thời minh họa khối DO kiểm tra vượt nợ dùng RAISE EXCEPTION để hủy giao dịch.

```sql
BEGIN;
INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
SELECT tuition_id, 500000, 'CASH', 4, 'Test rollback'
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';
SELECT payment_id, amount, note FROM payments WHERE note = 'Test rollback';
ROLLBACK;

DO $$
DECLARE
    v_tid  INT;
    v_debt BIGINT;
    v_amt  BIGINT := 50000000;
BEGIN
    SELECT tuition_id, (total_amount - paid_amount)
    INTO   v_tid, v_debt
    FROM   tuitions
    WHERE  student_id = '202410001' AND semester_id = '20251';

    IF v_amt > v_debt THEN
        RAISE EXCEPTION 'Transaction aborted: payment (%) exceeds remaining debt (%)', v_amt, v_debt;
    END IF;

    INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
    VALUES (v_tid, v_amt, 'CASH', 4, 'Demo tx');
EXCEPTION WHEN OTHERS THEN
    RAISE NOTICE 'Rolled back cleanly: %', SQLERRM;
END $$;

SELECT student_id, semester_id, total_amount, paid_amount, status
FROM   tuitions
WHERE  student_id = '202410001' AND semester_id = '20251';
```

*[Chèn ảnh chụp kết quả Câu 18 tại đây]*

#### Câu 19 — `NC - Role/Permission [Nhóm B]`

- **Mô tả yêu cầu**: Tạo role role_cong_cashier, cấp quyền SELECT trên tuitions, semesters, payments và INSERT trên payments, tạm cấp rồi thu hồi SELECT trên audit_logs và kiểm tra quyền qua information_schema.role_table_grants.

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

*[Chèn ảnh chụp kết quả Câu 19 tại đây]*

#### Câu 20 — `NC - Backup/Restore [Nhóm B]`

- **Mô tả yêu cầu**: Sao lưu bảng danh mục không khóa ngoại 'semesters' từ CSDL academic_mgmt ra file semesters_backup.sql, khôi phục vào CSDL rỗng 'kiemtra' và đối chiếu COUNT(*).

```sql
-- Lệnh chạy trên Terminal (PowerShell / cmd):
--   pg_dump -U postgres -d academic_mgmt -t semesters -f semesters_backup.sql
--   psql -U postgres -d kiemtra -f semesters_backup.sql
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) AS semesters_restored FROM semesters;"
SELECT COUNT(*) AS semesters_source_count FROM semesters;
```

*[Chèn ảnh chụp kết quả Câu 20 tại đây]*
