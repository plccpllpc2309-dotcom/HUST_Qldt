-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  07 — Reset Roles (matches w9_trans_reset.sql)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
--  Chỉ chạy khi muốn xóa toàn bộ role của dự án để chạy lại 05_roles_security.sql.
-- =====================================================================
SET client_min_messages = warning;

-- Chuyển đối tượng sở hữu cho postgres, thu hồi quyền
DO $$
DECLARE r text;
BEGIN
    FOREACH r IN ARRAY ARRAY[
        'app_user',
        'academic_lan',
        'finance_minh',
        'readonly_report_role',
        'academic_role',
        'finance_role'
    ]
    LOOP
        IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
            EXECUTE format('REASSIGN OWNED BY %I TO postgres', r);
            EXECUTE format('DROP OWNED BY %I', r);
        END IF;
    END LOOP;
END $$;

-- Xóa role
DROP ROLE IF EXISTS app_user, academic_lan, finance_minh, readonly_report_role, academic_role, finance_role;

-- Kiểm tra kết quả
SELECT CASE WHEN COUNT(*) = 0 THEN 'All project roles dropped cleanly'
            ELSE 'Remaining roles: ' || string_agg(rolname, ', ') END AS result
FROM   pg_roles
WHERE  rolname IN ('app_user', 'academic_lan', 'finance_minh', 'readonly_report_role', 'academic_role', 'finance_role');
