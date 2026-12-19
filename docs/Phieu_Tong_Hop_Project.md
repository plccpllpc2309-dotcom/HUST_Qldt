# PHIẾU TỔNG HỢP THÔNG TIN PROJECT (MỤC 2.3)

**Tên đề tài**: Hệ thống Cơ sở dữ liệu Quản lý Đào tạo (HUST QLDT — Academic Management System)  
**Hệ quản trị CSDL**: PostgreSQL (`academic_mgmt`) + Java JDBC Terminal  
**Thành viên nhóm**:
1. Bùi Đức Sơn — MSSV: `202417193` (Lớp `IT-E7` Global ICT)
2. Phạm Đức Gia Bảo — MSSV: `202417101` (Lớp `IT-E7` Global ICT)
3. Phạm Lê Công — MSSV: `202417102` (Lớp `IT-E7` Global ICT)

---

## 1. Thông tin tổng quan Cơ sở dữ liệu

| Hạng mục | Giá trị thực tế trong CSDL | Trang tham chiếu trong Báo cáo PDF |
|---|---|---|
| Tổng số bảng | **18 bảng** (chuẩn hóa 3NF, không dư thừa phụ thuộc bắc cầu) | Trang 2–3 |
| Số dòng bảng chính | `registrations`: **1.637 dòng**<br>`grades`: **1.637 dòng**<br>`tuitions`: **833 dòng**<br>`payments`: **~667 dòng**<br>`students`: **180 dòng** (`15` tài khoản mẫu + `165` bulk) \| `courses`: **24** \| `class_sections`: **109** (`audit_logs`: **> 4.200 dòng**) | Trang 3 |
| Các loại ràng buộc đã dùng | `PRIMARY KEY`, `FOREIGN KEY` (`ON UPDATE CASCADE` / `ON DELETE RESTRICT` & `CASCADE`), `UNIQUE`, `CHECK` (6+ biểu thức), `NOT NULL`, `DEFAULT`, Partial Unique Index | Trang 2–3 |
| Thành phần nâng cao của CSDL | **7 Views** (`5` `security_invoker`), **15 Functions** (`SECURITY DEFINER` gateway/showcase/RLS), **3 Stored Procedures** (`CALL`), **14 Triggers**, **12 Indexes**, **12 Roles & RLS Policies** | Trang 1–3 |
| Số truy vấn hiển thị trên Java Terminal | **5 truy vấn tổng hợp** (`DemoDao` qua `fn_demo_*`) + **đăng nhập phân quyền 6 vai trò** (`db_student`..`db_admin` + RLS) + **SQL Console `psql`-style** (`\d`, `\l`, `\du`, `\dp`, `\df`, `\di`, `\run`) | Trang 1–2 |

---

## 2. Bảng tổng hợp 20 câu lệnh cá nhân (Mục 2.2)

| Thành viên (MSSV) | Tổng số câu CB | Số câu `SELECT` (CB) | Truy vấn lồng (A) | CTE (A) | View (A) | Index (A) | Function (B) | Procedure (B) | Trigger (B) | Transaction (B) | Role/Permission (B) | Backup/Restore (B) | Trang trong Báo cáo |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| **Bùi Đức Sơn** (`202417193`) | **10** | **7** (Câu 1–7) | ☑ Câu 11 | ☑ Câu 12 | ☑ Câu 13 | ☑ Câu 14 | ☑ Câu 15 | ☑ Câu 16 | ☑ Câu 17 | ☑ Câu 18 | ☑ Câu 19 | ☑ Câu 20 (`rooms`) | Trang 3–7 |
| **Phạm Đức Gia Bảo** (`202417101`) | **10** | **7** (Câu 1–7) | ☑ Câu 11 | ☑ Câu 12 | ☑ Câu 13 | ☑ Câu 14 | ☑ Câu 15 | ☑ Câu 16 | ☑ Câu 17 | ☑ Câu 18 | ☑ Câu 19 | ☑ Câu 20 (`faculties`) | Trang 7–11 |
| **Phạm Lê Công** (`202417102`) | **10** | **7** (Câu 1–7) | ☑ Câu 11 | ☑ Câu 12 | ☑ Câu 13 | ☑ Câu 14 | ☑ Câu 15 | ☑ Câu 16 | ☑ Câu 17 | ☑ Câu 18 | ☑ Câu 19 | ☑ Câu 20 (`semesters`) | Trang 11–15 |

> **Ghi chú đối chiếu**: Số trang trên khớp với bản `docs/Bao_Cao_Bai_Tap_Lon.pdf` hiện tại (**15 trang**, chưa chèn ảnh chụp). Sau khi chèn 60 ảnh chụp kết quả và xuất lại PDF cuối trước hạn **23h59 ngày 19/12**, cập nhật lại số trang nếu có thay đổi.
