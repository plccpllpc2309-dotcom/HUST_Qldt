# HƯỚNG DẪN LUYỆN THI THỰC HÀNH TRỰC TIẾP (12 PHÚT — MỤC 3.2 & MỤC 4)

Tài liệu này giúp cả 3 thành viên luyện tập biến đổi nhanh các câu `CB` và `NC` trong bài kiểm tra thực hành trực tiếp (đóng file code, ngắt Internet, chỉ xem đề yêu cầu trong Báo cáo PDF + thao tác trên PostgreSQL/DBeaver/psql, viết kết quả vào `MSSV.sql`).

---

## 1. Checklist chuẩn bị môi trường trước giờ thi (Bắt buộc — Mục 6 & Mục 7)

- [ ] Máy cài PostgreSQL `>= 14`, đã cấu hình `PATH` để gọi trực tiếp `pg_dump` và `psql` từ Terminal (`psql --version`, `pg_dump --version`).
- [ ] Đã chạy đầy đủ `sql/00_create_databases.sql` .. `sql/05_roles_security.sql` trên CSDL `academic_mgmt`.
- [ ] Đã tạo sẵn **CSDL rỗng `kiemtra`** (`CREATE DATABASE kiemtra;`) — dùng cho câu Backup/Restore.
- [ ] Đã kiểm tra đăng nhập quyền quản trị (`postgres`) để tạo được role khi bốc câu Role/Permission.
- [ ] Đã nhớ tên bảng, cột khóa chính/khóa ngoại cốt lõi của phân hệ mình phụ trách và tên file nộp `MSSV.sql`.

---

## 2. Thẻ biến đổi câu Cơ bản (CB — Bốc 2 câu `SELECT` + Thẻ số 1..4)

> **Nhớ nguyên tắc bắt buộc (Mục 3.2)**: Trước khi nhấn Run với câu CB, phải **dự đoán miệng kết quả sẽ tăng hay giảm số dòng (nhiều hay ít dòng hơn) và vì sao**!

| Thẻ | Yêu cầu biến đổi | Cách sửa nhanh trên câu `SELECT` của nhóm | Dự đoán số dòng thay đổi |
|---|---|---|---|
| **Thẻ 1** | Bổ sung `JOIN` với một bảng liên quan để lấy thêm thông tin (ví dụ hiện tên thay cho mã) | Ví dụ `student_id` → `JOIN students ... JOIN user_accounts u ON u.user_id = s.user_id` lấy `u.full_name`; hoặc `course_id` → `JOIN courses` lấy `course_name`; hoặc `lecturer_id` → `JOIN lecturers JOIN user_accounts` lấy tên GV | Thường **giữ nguyên số dòng** (JOIN qua FK `NOT NULL` 1-N) hoặc tăng nếu JOIN 1-N (như `class_sections` → `schedules`). |
| **Thẻ 2** | Đổi cột thống kê hoặc đổi hàm tổng hợp (`COUNT`, `SUM`, `AVG`, `MAX`, `MIN`) | Ví dụ đổi `COUNT(*)` thành `SUM(c.credits)`, hoặc đổi `AVG(g.total_score)` thành `MAX(g.total_score), MIN(g.total_score)`, hoặc đổi `GROUP BY semester_id` thành `GROUP BY program_code` | Số dòng thay đổi theo **số lượng nhóm mới** của cột trong `GROUP BY`. |
| **Thẻ 3** | Bổ sung điều kiện `HAVING` để lọc kết quả sau `GROUP BY` | Thêm `HAVING COUNT(*) >= 5` hoặc `HAVING SUM(total_amount - paid_amount) > 1000000` hoặc `HAVING AVG(total_score) >= 7.0` | **Ít dòng hơn hoặc bằng**, vì `HAVING` loại bỏ các nhóm không đạt ngưỡng. |
| **Thẻ 4** | Bổ sung hoặc thay đổi điều kiện `WHERE`, kết hợp `ORDER BY ... LIMIT N` | Thêm điều kiện lọc (`AND g.letter_grade = 'A'` hoặc `AND cs.semester_id = '20242'`) và kết thúc bằng `ORDER BY ... DESC LIMIT 5` | **Ít dòng hơn hoặc tối đa `N` dòng** do `WHERE` siết lọc và `LIMIT N` cắt bớt kết quả. |

---

## 3. Thẻ biến đổi câu Nâng cao (NC — Bốc 1 câu Nhóm A + 1 câu Nhóm B, mỗi câu tối đa 4 phút)

### Nhóm A (Câu 11–14)
1. **Truy vấn lồng (Subquery — Câu 11)**:
   - *Biến đổi*: Đổi điều kiện ở truy vấn con (ví dụ `> AVG(...)` thành `>= MAX(...)` hoặc thêm `WHERE status = 'CLOSED'`), **hoặc** viết lại câu `IN` / `NOT IN` bằng `LEFT JOIN ... WHERE ... IS NULL` (hoặc `JOIN` trực tiếp).
2. **CTE (`WITH` — Câu 12)**:
   - *Biến đổi*: Thêm một bước tính toán mới trong CTE hoặc truy vấn ngoài (ví dụ thêm `ROUND(..., 2)` tỷ lệ phần trăm, hoặc thêm `WHERE` lọc điều kiện ở CTE như `AND cs.semester_id = '20242'`).
3. **View (Câu 13)**:
   - *Biến đổi*: Dùng `CREATE OR REPLACE VIEW vw_... AS ...`, **đặt cột mới ở cuối danh sách `SELECT`** (tránh lỗi đổi thứ tự cột trong PostgreSQL), rồi chạy `SELECT * FROM vw_...;` kiểm tra.
4. **Index (Câu 14)**:
   - *Biến đổi*: Giảng viên chỉ định một truy vấn mới → `CREATE INDEX idx_test ON ten_bang(cot_loc);`, chạy `SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'ten_bang';` rồi chạy `EXPLAIN SELECT ...` và **giải thích planner có dùng index hay không (vì sao — ví dụ bảng nhỏ / tỷ lệ khớp cao thì planner vẫn chọn Seq Scan)**.

### Nhóm B (Câu 15–20)
5. **Function (Câu 15)**:
   - *Biến đổi*: **Phải `DROP FUNCTION IF EXISTS ten_ham(kieu_cu);` trước** khi tạo lại hàm có thêm tham số mới (tránh trùng tên overload hai hàm!), dùng tham số mới trong `WHERE`, rồi gọi `SELECT ten_ham(ts1, ts2);`.
6. **Procedure (Câu 16)**:
   - *Biến đổi*: `CREATE OR REPLACE PROCEDURE sp_...(...)` thêm 1 tham số hoặc 1 bước `IF ... RAISE EXCEPTION` / bước `UPDATE`, gọi bằng `CALL sp_...(...);` rồi `SELECT` kiểm tra bảng đã thay đổi.
7. **Trigger (Câu 17)**:
   - *Biến đổi*: Dùng `CREATE OR REPLACE FUNCTION fn_...()` bổ sung thêm 1 điều kiện kiểm tra dùng `NEW.ten_cot` (không cần `CREATE TRIGGER` lại nếu tên hàm giữ nguyên), sau đó chạy lệnh `INSERT`/`UPDATE` kích hoạt điều kiện mới để chứng minh.
8. **Transaction (Câu 18)**:
   - *Biến đổi*: Viết khối `DO $$ BEGIN ... IF ... THEN RAISE EXCEPTION 'Thong bao loi'; END IF; END $$;`, chạy chứng minh cả hai trường hợp: thỏa điều kiện (thành công) và không thỏa (bị hủy, rollback).
9. **Role/Permission (Câu 19)**:
   - *Biến đổi*: Dùng `GRANT <quyền khác> ON <bảng> TO <role>;` hoặc `REVOKE <quyền> ON <bảng> FROM <role>;`, rồi kiểm tra ngay bằng:
     ```sql
     SELECT grantee, table_name, privilege_type
     FROM   information_schema.role_table_grants
     WHERE  grantee = 'ten_role';
     ```
10. **Backup/Restore (Câu 20)**:
    - *Biến đổi*: Sao lưu & khôi phục **một bảng danh mục KHÔNG có khóa ngoại** khác với bảng đã làm trong báo cáo!
    - Trong hệ thống `academic_mgmt`, có **4 bảng danh mục hoàn toàn không có khóa ngoại**:
      1. `roles`
      2. `faculties`
      3. `rooms`
      4. `semesters`
    - *Mẫu lệnh chạy trên Terminal*:
      ```powershell
      pg_dump -U postgres -d academic_mgmt -t roles -f roles_bk.sql
      psql -U postgres -d kiemtra -f roles_bk.sql
      psql -U postgres -d academic_mgmt -c "SELECT COUNT(*) FROM roles;"
      psql -U postgres -d kiemtra -c "SELECT COUNT(*) FROM roles;"
      ```
      *(Thay `roles` bằng bảng không FK khác với bảng gốc trong Câu 20 của mình: ví dụ Sơn đổi `rooms → roles`, Bảo đổi `faculties → semesters`, Công đổi `semesters → faculties`.)*
