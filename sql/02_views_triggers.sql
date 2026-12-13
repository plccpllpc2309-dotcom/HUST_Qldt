-- =====================================================================
--  ACADEMIC MANAGEMENT SYSTEM DATABASE (HUST QLDT)
--  02 — Views, Stored Functions, and Triggers (HUST Week 7 Patterns)
--  DBeaver: chọn database academic_mgmt (đăng nhập postgres) → SQL Editor
--  → mở file này → Execute SQL Script (Alt+X).
-- =====================================================================
SET client_min_messages = warning;

-- =====================================================================
--  PART 1 — TRIGGER FUNCTIONS
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_touch_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_check_section_capacity()
RETURNS TRIGGER AS $$
DECLARE
    v_room_cap INT;
BEGIN
    IF NEW.room_id IS NOT NULL THEN
        SELECT capacity INTO v_room_cap
        FROM   rooms
        WHERE  room_id = NEW.room_id;

        IF v_room_cap IS NOT NULL AND NEW.max_capacity > v_room_cap THEN
            RAISE EXCEPTION 'Section max_capacity (%) exceeds room % capacity (%)',
                NEW.max_capacity, NEW.room_id, v_room_cap;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_check_schedule_conflict()
RETURNS TRIGGER AS $$
DECLARE
    v_sem           VARCHAR(6);
    v_room          VARCHAR(15);
    v_lect          VARCHAR(10);
    v_status        VARCHAR(20);
    v_conflict_code VARCHAR(20);
BEGIN
    SELECT semester_id, room_id, lecturer_id, status
    INTO   v_sem, v_room, v_lect, v_status
    FROM   class_sections
    WHERE  section_id = NEW.section_id;

    IF v_status = 'CANCELLED' THEN
        RETURN NEW;
    END IF;

    IF v_room IS NOT NULL THEN
        SELECT cs2.section_code INTO v_conflict_code
        FROM   schedules s2
        JOIN   class_sections cs2 ON cs2.section_id = s2.section_id
        WHERE  cs2.semester_id = v_sem
          AND  cs2.status <> 'CANCELLED'
          AND  s2.section_id <> NEW.section_id
          AND  cs2.room_id = v_room
          AND  s2.day_of_week = NEW.day_of_week
          AND  s2.start_period <= NEW.end_period
          AND  NEW.start_period <= s2.end_period
        LIMIT  1;

        IF v_conflict_code IS NOT NULL THEN
            RAISE EXCEPTION 'Room % conflict with section % on day % (periods %-%)',
                v_room, v_conflict_code, NEW.day_of_week, NEW.start_period, NEW.end_period;
        END IF;
    END IF;

    IF v_lect IS NOT NULL THEN
        SELECT cs2.section_code INTO v_conflict_code
        FROM   schedules s2
        JOIN   class_sections cs2 ON cs2.section_id = s2.section_id
        WHERE  cs2.semester_id = v_sem
          AND  cs2.status <> 'CANCELLED'
          AND  s2.section_id <> NEW.section_id
          AND  cs2.lecturer_id = v_lect
          AND  s2.day_of_week = NEW.day_of_week
          AND  s2.start_period <= NEW.end_period
          AND  NEW.start_period <= s2.end_period
        LIMIT  1;

        IF v_conflict_code IS NOT NULL THEN
            RAISE EXCEPTION 'Lecturer % timetable conflict with section % on day % (periods %-%)',
                v_lect, v_conflict_code, NEW.day_of_week, NEW.start_period, NEW.end_period;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_check_section_assign_conflict()
RETURNS TRIGGER AS $$
DECLARE
    v_conflict_code VARCHAR(20);
BEGIN
    IF NEW.status = 'CANCELLED' THEN
        RETURN NEW;
    END IF;

    IF NEW.room_id IS NOT NULL THEN
        SELECT cs2.section_code INTO v_conflict_code
        FROM   schedules s1
        JOIN   schedules s2 ON s1.day_of_week = s2.day_of_week
                           AND s1.start_period <= s2.end_period
                           AND s2.start_period <= s1.end_period
        JOIN   class_sections cs2 ON cs2.section_id = s2.section_id
        WHERE  s1.section_id = NEW.section_id
          AND  s2.section_id <> NEW.section_id
          AND  cs2.semester_id = NEW.semester_id
          AND  cs2.status <> 'CANCELLED'
          AND  cs2.room_id = NEW.room_id
        LIMIT  1;

        IF v_conflict_code IS NOT NULL THEN
            RAISE EXCEPTION 'Room % assignment conflicts with section %',
                NEW.room_id, v_conflict_code;
        END IF;
    END IF;

    IF NEW.lecturer_id IS NOT NULL THEN
        SELECT cs2.section_code INTO v_conflict_code
        FROM   schedules s1
        JOIN   schedules s2 ON s1.day_of_week = s2.day_of_week
                           AND s1.start_period <= s2.end_period
                           AND s2.start_period <= s1.end_period
        JOIN   class_sections cs2 ON cs2.section_id = s2.section_id
        WHERE  s1.section_id = NEW.section_id
          AND  s2.section_id <> NEW.section_id
          AND  cs2.semester_id = NEW.semester_id
          AND  cs2.status <> 'CANCELLED'
          AND  cs2.lecturer_id = NEW.lecturer_id
        LIMIT  1;

        IF v_conflict_code IS NOT NULL THEN
            RAISE EXCEPTION 'Lecturer % assignment conflicts with section %',
                NEW.lecturer_id, v_conflict_code;
        END IF;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_sync_registration_fields()
RETURNS TRIGGER AS $$
DECLARE
    v_course VARCHAR(10);
    v_sem    VARCHAR(6);
BEGIN
    SELECT course_id, semester_id INTO v_course, v_sem
    FROM   class_sections
    WHERE  section_id = NEW.section_id;

    IF v_course IS NULL THEN
        RAISE EXCEPTION 'Class section % does not exist', NEW.section_id;
    END IF;

    NEW.course_id   := v_course;
    NEW.semester_id := v_sem;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_grade_calc_and_lock()
RETURNS TRIGGER AS $$
DECLARE
    v_allow TEXT;
BEGIN
    IF TG_OP IN ('UPDATE', 'DELETE') AND OLD.status = 'LOCKED' THEN
        v_allow := COALESCE(current_setting('app.allow_locked_grade_edit', true), 'false');
        IF v_allow <> 'true' THEN
            RAISE EXCEPTION 'Locked grade (grade_id=%) cannot be modified without authorization', OLD.grade_id;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    IF NEW.midterm_score IS NOT NULL AND NEW.final_score IS NOT NULL THEN
        NEW.total_score := ROUND(NEW.midterm_score * NEW.midterm_weight + NEW.final_score * NEW.final_weight, 1);
        IF NEW.total_score >= 9.5 THEN
            NEW.letter_grade := 'A+';
            NEW.grade_point  := 4.00;
        ELSIF NEW.total_score >= 8.5 THEN
            NEW.letter_grade := 'A';
            NEW.grade_point  := 4.00;
        ELSIF NEW.total_score >= 8.0 THEN
            NEW.letter_grade := 'B+';
            NEW.grade_point  := 3.50;
        ELSIF NEW.total_score >= 7.0 THEN
            NEW.letter_grade := 'B';
            NEW.grade_point  := 3.00;
        ELSIF NEW.total_score >= 6.5 THEN
            NEW.letter_grade := 'C+';
            NEW.grade_point  := 2.50;
        ELSIF NEW.total_score >= 5.5 THEN
            NEW.letter_grade := 'C';
            NEW.grade_point  := 2.00;
        ELSIF NEW.total_score >= 5.0 THEN
            NEW.letter_grade := 'D+';
            NEW.grade_point  := 1.50;
        ELSIF NEW.total_score >= 4.0 THEN
            NEW.letter_grade := 'D';
            NEW.grade_point  := 1.00;
        ELSE
            NEW.letter_grade := 'F';
            NEW.grade_point  := 0.00;
        END IF;
    ELSE
        NEW.total_score  := NULL;
        NEW.letter_grade := NULL;
        NEW.grade_point  := NULL;
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fn_audit_row()
RETURNS TRIGGER AS $$
DECLARE
    v_actor  INT;
    v_rec_id VARCHAR(50);
    v_detail TEXT;
BEGIN
    BEGIN
        v_actor := NULLIF(current_setting('app.current_user_id', true), '')::INT;
    EXCEPTION WHEN OTHERS THEN
        v_actor := NULL;
    END;

    IF TG_TABLE_NAME = 'registrations' THEN
        IF TG_OP = 'DELETE' THEN
            v_rec_id := OLD.registration_id::TEXT;
            v_detail := format('student=%s section=%s status=%s', OLD.student_id, OLD.section_id, OLD.status);
        ELSE
            v_rec_id := NEW.registration_id::TEXT;
            v_detail := format('student=%s section=%s status=%s', NEW.student_id, NEW.section_id, NEW.status);
        END IF;
    ELSIF TG_TABLE_NAME = 'grades' THEN
        IF TG_OP = 'DELETE' THEN
            v_rec_id := OLD.grade_id::TEXT;
            v_detail := format('reg=%s status=%s', OLD.registration_id, OLD.status);
        ELSE
            v_rec_id := NEW.grade_id::TEXT;
            v_detail := format('reg=%s mid=%s fin=%s total=%s letter=%s status=%s',
                NEW.registration_id, NEW.midterm_score, NEW.final_score,
                NEW.total_score, NEW.letter_grade, NEW.status);
        END IF;
    ELSIF TG_TABLE_NAME = 'payments' THEN
        IF TG_OP = 'DELETE' THEN
            v_rec_id := OLD.payment_id::TEXT;
            v_detail := format('tuition=%s amount=%s', OLD.tuition_id, OLD.amount);
        ELSE
            v_rec_id := NEW.payment_id::TEXT;
            v_detail := format('tuition=%s amount=%s method=%s', NEW.tuition_id, NEW.amount, NEW.payment_method);
        END IF;
    ELSIF TG_TABLE_NAME = 'user_accounts' THEN
        IF TG_OP = 'DELETE' THEN
            v_rec_id := OLD.user_id::TEXT;
            v_detail := format('username=%s role_id=%s active=%s', OLD.username, OLD.role_id, OLD.is_active);
        ELSE
            v_rec_id := NEW.user_id::TEXT;
            v_detail := format('username=%s role_id=%s active=%s', NEW.username, NEW.role_id, NEW.is_active);
        END IF;
    ELSIF TG_TABLE_NAME = 'class_sections' THEN
        IF TG_OP = 'DELETE' THEN
            v_rec_id := OLD.section_id::TEXT;
            v_detail := format('code=%s course=%s sem=%s status=%s', OLD.section_code, OLD.course_id, OLD.semester_id, OLD.status);
        ELSE
            v_rec_id := NEW.section_id::TEXT;
            v_detail := format('code=%s course=%s sem=%s status=%s', NEW.section_code, NEW.course_id, NEW.semester_id, NEW.status);
        END IF;
    END IF;

    INSERT INTO audit_logs (table_name, action, record_id, actor_user_id, detail)
    VALUES (TG_TABLE_NAME, TG_OP, v_rec_id, v_actor, v_detail);

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
--  PART 2 — BUSINESS FUNCTIONS (Tuition Recalculation)
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_recalculate_tuition(p_student_id VARCHAR, p_semester_id VARCHAR)
RETURNS BIGINT AS $$
DECLARE
    v_rate        BIGINT;
    v_credits     INT;
    v_total       BIGINT;
    v_init_status VARCHAR(20);
BEGIN
    SELECT tuition_per_credit INTO v_rate
    FROM   semesters
    WHERE  semester_id = p_semester_id;

    IF v_rate IS NULL THEN
        RAISE EXCEPTION 'Semester % not found', p_semester_id;
    END IF;

    SELECT COALESCE(SUM(c.credits), 0)::INT INTO v_credits
    FROM   registrations r
    JOIN   courses c ON c.course_id = r.course_id
    WHERE  r.student_id  = p_student_id
      AND  r.semester_id = p_semester_id
      AND  r.status      = 'REGISTERED';

    v_total       := v_credits * v_rate;
    v_init_status := CASE WHEN v_total = 0 THEN 'PAID' ELSE 'UNPAID' END;

    INSERT INTO tuitions (student_id, semester_id, total_credits, rate_per_credit, total_amount, paid_amount, status)
    VALUES (p_student_id, p_semester_id, v_credits, v_rate, v_total, 0, v_init_status)
    ON CONFLICT (student_id, semester_id)
    DO UPDATE SET
        total_credits   = EXCLUDED.total_credits,
        rate_per_credit = EXCLUDED.rate_per_credit,
        total_amount    = EXCLUDED.total_amount,
        status = CASE
            WHEN EXCLUDED.total_amount = 0 OR tuitions.paid_amount >= EXCLUDED.total_amount THEN 'PAID'
            WHEN tuitions.paid_amount > 0 THEN 'PARTIAL'
            ELSE 'UNPAID'
        END,
        updated_at = CURRENT_TIMESTAMP;

    RETURN v_total;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
--  PART 3 — VIEWS (7 Reporting & Application Views)
-- =====================================================================

CREATE OR REPLACE VIEW vw_open_sections AS
SELECT cs.section_id,
       cs.section_code,
       cs.semester_id,
       cs.course_id,
       c.course_name,
       c.credits,
       cs.lecturer_id,
       COALESCE(u.full_name, 'TBA') AS lecturer_name,
       COALESCE(cs.room_id, 'TBA')  AS room_id,
       cs.max_capacity,
       cs.min_capacity,
       (SELECT COUNT(*) FROM registrations r WHERE r.section_id = cs.section_id AND r.status = 'REGISTERED')::INT AS enrolled_count,
       (cs.max_capacity - (SELECT COUNT(*) FROM registrations r WHERE r.section_id = cs.section_id AND r.status = 'REGISTERED'))::INT AS remaining_slots,
       COALESCE((
           SELECT STRING_AGG(
               CASE sc.day_of_week
                   WHEN 1 THEN 'Mon' WHEN 2 THEN 'Tue' WHEN 3 THEN 'Wed'
                   WHEN 4 THEN 'Thu' WHEN 5 THEN 'Fri' WHEN 6 THEN 'Sat' ELSE 'Sun'
               END || ' P' || sc.start_period || '-P' || sc.end_period,
               ', ' ORDER BY sc.day_of_week, sc.start_period
           )
           FROM schedules sc
           WHERE sc.section_id = cs.section_id
       ), 'TBA') AS schedule_text,
       cs.status,
       cs.created_at
FROM   class_sections cs
JOIN   courses c       ON c.course_id   = cs.course_id
LEFT JOIN lecturers l  ON l.lecturer_id = cs.lecturer_id
LEFT JOIN user_accounts u ON u.user_id  = l.user_id
WHERE  cs.status = 'OPEN';

CREATE OR REPLACE VIEW vw_student_timetable AS
SELECT r.student_id,
       r.semester_id,
       r.registration_id,
       cs.section_id,
       cs.section_code,
       cs.course_id,
       c.course_name,
       c.credits,
       COALESCE(cs.room_id, 'TBA')  AS room_id,
       COALESCE(u.full_name, 'TBA') AS lecturer_name,
       sc.day_of_week,
       sc.start_period,
       sc.end_period
FROM   registrations r
JOIN   class_sections cs  ON cs.section_id = r.section_id
JOIN   courses c          ON c.course_id   = cs.course_id
LEFT JOIN schedules sc    ON sc.section_id = cs.section_id
LEFT JOIN lecturers l     ON l.lecturer_id = cs.lecturer_id
LEFT JOIN user_accounts u ON u.user_id     = l.user_id
WHERE  r.status = 'REGISTERED';

CREATE OR REPLACE VIEW vw_student_transcript AS
SELECT g.grade_id,
       r.registration_id,
       r.student_id,
       u.full_name AS student_name,
       r.semester_id,
       cs.section_id,
       cs.section_code,
       r.course_id,
       c.course_name,
       c.credits,
       g.midterm_score,
       g.final_score,
       g.midterm_weight,
       g.final_weight,
       g.total_score,
       g.letter_grade,
       g.grade_point,
       g.status AS grade_status
FROM   grades g
JOIN   registrations r   ON r.registration_id = g.registration_id
JOIN   class_sections cs ON cs.section_id     = r.section_id
JOIN   courses c         ON c.course_id       = r.course_id
JOIN   students s        ON s.student_id      = r.student_id
JOIN   user_accounts u   ON u.user_id         = s.user_id
WHERE  r.status = 'REGISTERED';

CREATE OR REPLACE VIEW vw_student_gpa AS
SELECT r.student_id,
       r.semester_id,
       COALESCE(SUM(c.credits), 0)::INT AS total_credits,
       COALESCE(SUM(CASE WHEN g.letter_grade <> 'F' THEN c.credits ELSE 0 END), 0)::INT AS passed_credits,
       COALESCE(SUM(CASE WHEN g.letter_grade = 'F'  THEN c.credits ELSE 0 END), 0)::INT AS failed_credits,
       COALESCE(ROUND(SUM(g.grade_point * c.credits) / NULLIF(SUM(c.credits), 0), 2), 0.00) AS gpa
FROM   registrations r
JOIN   grades g  ON g.registration_id = r.registration_id
JOIN   courses c ON c.course_id       = r.course_id
WHERE  r.status = 'REGISTERED'
  AND  g.status = 'LOCKED'
  AND  g.grade_point IS NOT NULL
GROUP  BY r.student_id, r.semester_id;

CREATE OR REPLACE VIEW vw_student_cpa AS
WITH best_course AS (
    SELECT r.student_id,
           r.course_id,
           c.credits,
           MAX(g.grade_point) AS best_gp
    FROM   registrations r
    JOIN   grades g  ON g.registration_id = r.registration_id
    JOIN   courses c ON c.course_id       = r.course_id
    WHERE  r.status = 'REGISTERED'
      AND  g.status = 'LOCKED'
      AND  g.grade_point IS NOT NULL
    GROUP  BY r.student_id, r.course_id, c.credits
)
SELECT s.student_id,
       u.full_name AS student_name,
       s.academic_status,
       s.max_credits_allowed,
       COALESCE(SUM(CASE WHEN bc.best_gp >= 1.00 THEN bc.credits ELSE 0 END), 0)::INT AS accumulated_credits,
       COALESCE(SUM(CASE WHEN bc.best_gp <  1.00 THEN bc.credits ELSE 0 END), 0)::INT AS failed_credits,
       COALESCE(ROUND(SUM(bc.best_gp * bc.credits) / NULLIF(SUM(bc.credits), 0), 2), 0.00) AS cpa
FROM   students s
JOIN   user_accounts u  ON u.user_id     = s.user_id
LEFT JOIN best_course bc ON bc.student_id = s.student_id
GROUP  BY s.student_id, u.full_name, s.academic_status, s.max_credits_allowed;

CREATE OR REPLACE VIEW vw_tuition_debt AS
SELECT t.tuition_id,
       t.student_id,
       u.full_name AS student_name,
       t.semester_id,
       t.total_credits,
       t.rate_per_credit,
       t.total_amount,
       t.paid_amount,
       (t.total_amount - t.paid_amount) AS remaining_debt,
       t.status
FROM   tuitions t
JOIN   students s      ON s.student_id = t.student_id
JOIN   user_accounts u ON u.user_id    = s.user_id;

CREATE OR REPLACE VIEW vw_grade_distribution AS
SELECT r.semester_id,
       r.course_id,
       c.course_name,
       COUNT(*)::INT                                             AS total_graded,
       COUNT(*) FILTER (WHERE g.letter_grade = 'A+')::INT        AS a_plus_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'A')::INT         AS a_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'B+')::INT        AS b_plus_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'B')::INT         AS b_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'C+')::INT        AS c_plus_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'C')::INT         AS c_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'D+')::INT        AS d_plus_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'D')::INT         AS d_cnt,
       COUNT(*) FILTER (WHERE g.letter_grade = 'F')::INT         AS f_cnt,
       ROUND(AVG(g.total_score), 2)                              AS avg_score
FROM   grades g
JOIN   registrations r ON r.registration_id = g.registration_id
JOIN   courses c       ON c.course_id       = r.course_id
WHERE  r.status = 'REGISTERED'
  AND  g.status = 'LOCKED'
GROUP  BY r.semester_id, r.course_id, c.course_name;

-- =====================================================================
--  PART 4 — ACADEMIC WARNING EVALUATION FUNCTION
-- =====================================================================

CREATE OR REPLACE FUNCTION fn_evaluate_academic_warnings(p_semester_id VARCHAR)
RETURNS INT AS $$
DECLARE
    v_updated INT := 0;
BEGIN
    UPDATE students s
    SET academic_status = CASE
            WHEN cpa.failed_credits <= 8  THEN 'ACTIVE'
            WHEN cpa.failed_credits <= 16 THEN 'WARNING_1'
            WHEN cpa.failed_credits <= 24 THEN 'WARNING_2'
            ELSE 'WARNING_3'
        END,
        max_credits_allowed = CASE
            WHEN cpa.failed_credits <= 8  THEN 24
            WHEN cpa.failed_credits <= 16 THEN 18
            WHEN cpa.failed_credits <= 24 THEN 14
            ELSE 12
        END
    FROM vw_student_cpa cpa
    WHERE cpa.student_id = s.student_id
      AND s.academic_status <> 'GRADUATED'
      AND EXISTS (
          SELECT 1
          FROM   registrations r
          WHERE  r.student_id  = s.student_id
            AND  r.semester_id = p_semester_id
      );

    GET DIAGNOSTICS v_updated = ROW_COUNT;
    RETURN v_updated;
END;
$$ LANGUAGE plpgsql;

-- =====================================================================
--  PART 5 — TRIGGERS (14 Triggers)
-- =====================================================================

DROP TRIGGER IF EXISTS trg_touch_class_sections ON class_sections;
CREATE TRIGGER trg_touch_class_sections
BEFORE UPDATE ON class_sections
FOR EACH ROW EXECUTE FUNCTION fn_touch_updated_at();

DROP TRIGGER IF EXISTS trg_touch_registrations ON registrations;
CREATE TRIGGER trg_touch_registrations
BEFORE UPDATE ON registrations
FOR EACH ROW EXECUTE FUNCTION fn_touch_updated_at();

DROP TRIGGER IF EXISTS trg_touch_grades ON grades;
CREATE TRIGGER trg_touch_grades
BEFORE UPDATE ON grades
FOR EACH ROW EXECUTE FUNCTION fn_touch_updated_at();

DROP TRIGGER IF EXISTS trg_touch_tuitions ON tuitions;
CREATE TRIGGER trg_touch_tuitions
BEFORE UPDATE ON tuitions
FOR EACH ROW EXECUTE FUNCTION fn_touch_updated_at();

DROP TRIGGER IF EXISTS trg_section_capacity_check ON class_sections;
CREATE TRIGGER trg_section_capacity_check
BEFORE INSERT OR UPDATE OF room_id, max_capacity ON class_sections
FOR EACH ROW EXECUTE FUNCTION fn_check_section_capacity();

DROP TRIGGER IF EXISTS trg_schedule_conflict_check ON schedules;
CREATE TRIGGER trg_schedule_conflict_check
BEFORE INSERT OR UPDATE ON schedules
FOR EACH ROW EXECUTE FUNCTION fn_check_schedule_conflict();

DROP TRIGGER IF EXISTS trg_section_assign_conflict_check ON class_sections;
CREATE TRIGGER trg_section_assign_conflict_check
BEFORE UPDATE OF room_id, lecturer_id, status ON class_sections
FOR EACH ROW
WHEN (NEW.status <> 'CANCELLED')
EXECUTE FUNCTION fn_check_section_assign_conflict();

DROP TRIGGER IF EXISTS trg_registration_sync ON registrations;
CREATE TRIGGER trg_registration_sync
BEFORE INSERT ON registrations
FOR EACH ROW EXECUTE FUNCTION fn_sync_registration_fields();

DROP TRIGGER IF EXISTS trg_grade_calc_and_lock ON grades;
CREATE TRIGGER trg_grade_calc_and_lock
BEFORE INSERT OR UPDATE OR DELETE ON grades
FOR EACH ROW EXECUTE FUNCTION fn_grade_calc_and_lock();

DROP TRIGGER IF EXISTS trg_audit_registrations ON registrations;
CREATE TRIGGER trg_audit_registrations
AFTER INSERT OR UPDATE OR DELETE ON registrations
FOR EACH ROW EXECUTE FUNCTION fn_audit_row();

DROP TRIGGER IF EXISTS trg_audit_grades ON grades;
CREATE TRIGGER trg_audit_grades
AFTER INSERT OR UPDATE OR DELETE ON grades
FOR EACH ROW EXECUTE FUNCTION fn_audit_row();

DROP TRIGGER IF EXISTS trg_audit_payments ON payments;
CREATE TRIGGER trg_audit_payments
AFTER INSERT OR UPDATE OR DELETE ON payments
FOR EACH ROW EXECUTE FUNCTION fn_audit_row();

DROP TRIGGER IF EXISTS trg_audit_user_accounts ON user_accounts;
CREATE TRIGGER trg_audit_user_accounts
AFTER INSERT OR UPDATE OR DELETE ON user_accounts
FOR EACH ROW EXECUTE FUNCTION fn_audit_row();

DROP TRIGGER IF EXISTS trg_audit_class_sections ON class_sections;
CREATE TRIGGER trg_audit_class_sections
AFTER INSERT OR UPDATE OR DELETE ON class_sections
FOR EACH ROW EXECUTE FUNCTION fn_audit_row();

-- =====================================================================
--  QUICK CHECK — Views & Triggers
-- =====================================================================
SELECT viewname
FROM   pg_views
WHERE  schemaname = 'public'
ORDER  BY viewname;

SELECT tgname AS trigger_name,
       tgrelid::regclass AS table_name
FROM   pg_trigger
WHERE  NOT tgisinternal
ORDER  BY table_name, trigger_name;
