import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

public class RegistrationDao {
    final Connection c;

    public RegistrationDao(Connection c) {
        this.c = c;
    }

    static ClassSection toSection(ResultSet rs) throws SQLException {
        return new ClassSection(
            rs.getInt("section_id"),
            rs.getString("section_code"),
            rs.getString("semester_id"),
            rs.getString("course_id"),
            rs.getString("course_name"),
            rs.getInt("credits"),
            rs.getString("lecturer_name"),
            rs.getString("room_id"),
            rs.getInt("enrolled_count"),
            rs.getInt("max_capacity"),
            rs.getString("schedule_text"),
            rs.getString("status")
        );
    }

    public String getStudentProfile(String studentId) throws SQLException {
        String sql = """
            SELECT s.student_id, u.full_name, u.email, s.cohort, p.program_code, p.program_name,
                   s.academic_status, s.max_credits_allowed
            FROM students s
            JOIN user_accounts u ON u.user_id = s.user_id
            JOIN programs p ON p.program_id = s.program_id
            WHERE s.student_id = ?
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return "Student not found";
                }
                return String.format("%s | %s (%s) | %s - %s (%s) | status=%s | max_credits=%d",
                    rs.getString("student_id"),
                    rs.getString("full_name"),
                    rs.getString("email"),
                    rs.getString("program_code"),
                    rs.getString("program_name"),
                    rs.getString("cohort"),
                    rs.getString("academic_status"),
                    rs.getInt("max_credits_allowed"));
            }
        }
    }

    public List<String> getStudentCurriculum(String studentId) throws SQLException {
        String sql = """
            SELECT cu.recommended_term, c.course_id, c.course_name, c.credits, cu.is_mandatory,
                   COALESCE((SELECT STRING_AGG(cp.prereq_course_id, ', ' ORDER BY cp.prereq_course_id)
                             FROM course_prerequisites cp WHERE cp.course_id = c.course_id), '-') AS prereqs
            FROM students s
            JOIN curricula cu ON cu.program_id = s.program_id
            JOIN courses c ON c.course_id = cu.course_id
            WHERE s.student_id = ?
            ORDER BY cu.recommended_term, c.course_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("Term %d | %-7s %-34s %dcr | %-9s | prereq: %s",
                        rs.getInt("recommended_term"),
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("credits"),
                        rs.getBoolean("is_mandatory") ? "Mandatory" : "Elective",
                        rs.getString("prereqs")));
                }
            }
        }
        return list;
    }

    public List<ClassSection> searchOpenSections(String semesterId, String keyword) throws SQLException {
        String sql = """
            SELECT section_id, section_code, semester_id, course_id, course_name, credits,
                   lecturer_name, room_id, enrolled_count, max_capacity, schedule_text, status
            FROM vw_open_sections
            WHERE semester_id = ?
              AND (course_id ILIKE ? OR course_name ILIKE ? OR section_code ILIKE ?)
            ORDER BY section_id
            LIMIT 20
            """;
        List<ClassSection> list = new ArrayList<>();
        String pattern = "%" + keyword + "%";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            ps.setString(2, pattern);
            ps.setString(3, pattern);
            ps.setString(4, pattern);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toSection(rs));
                }
            }
        }
        return list;
    }

    public List<ClassSection> listOpenSections(String semesterId, int page, int pageSize) throws SQLException {
        if (page < 1 || pageSize <= 0) {
            throw new IllegalArgumentException("Invalid page or pageSize");
        }
        String sql = """
            SELECT section_id, section_code, semester_id, course_id, course_name, credits,
                   lecturer_name, room_id, enrolled_count, max_capacity, schedule_text, status
            FROM vw_open_sections
            WHERE semester_id = ?
            ORDER BY section_id
            LIMIT ? OFFSET ?
            """;
        List<ClassSection> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            ps.setInt(2, pageSize);
            ps.setInt(3, (page - 1) * pageSize);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toSection(rs));
                }
            }
        }
        return list;
    }

    public String registerClass(String studentId, int sectionId, boolean pause) throws SQLException {
        for (int attempt = 1; attempt <= 3; attempt++) {
            try {
                return registerClassOnce(studentId, sectionId, pause);
            } catch (SQLException e) {
                String state = e.getSQLState();
                if ("40001".equals(state) || "40P01".equals(state)) {
                    try {
                        Thread.sleep(50L * attempt);
                    } catch (InterruptedException ie) {
                        Thread.currentThread().interrupt();
                        throw e;
                    }
                    continue;
                }
                throw e;
            }
        }
        throw new SQLException("Registration failed after 3 retry attempts");
    }

    private String registerClassOnce(String studentId, int sectionId, boolean pause) throws SQLException {
        c.setAutoCommit(false);
        try {
            String courseId;
            String semesterId;
            int maxCapacity;
            int courseCredits;
            BigDecimal midtermWeight;
            BigDecimal finalWeight;
            String sectionStatus;
            boolean inWindow;

            String sqlLock = """
                SELECT cs.course_id, cs.semester_id, cs.max_capacity, cs.status,
                       c.credits, c.midterm_weight, c.final_weight,
                       (CURRENT_TIMESTAMP BETWEEN s.reg_start AND s.reg_end) AS in_window
                FROM class_sections cs
                JOIN courses c ON c.course_id = cs.course_id
                JOIN semesters s ON s.semester_id = cs.semester_id
                WHERE cs.section_id = ?
                FOR UPDATE OF cs
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlLock)) {
                ps.setInt(1, sectionId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        c.rollback();
                        return "Class section not found";
                    }
                    courseId = rs.getString("course_id");
                    semesterId = rs.getString("semester_id");
                    maxCapacity = rs.getInt("max_capacity");
                    sectionStatus = rs.getString("status");
                    courseCredits = rs.getInt("credits");
                    midtermWeight = rs.getBigDecimal("midterm_weight");
                    finalWeight = rs.getBigDecimal("final_weight");
                    inWindow = rs.getBoolean("in_window");
                }
            }

            if (!"OPEN".equals(sectionStatus)) {
                c.rollback();
                return "Class section is not OPEN (status=" + sectionStatus + ")";
            }
            if (!inWindow) {
                c.rollback();
                return "Registration period is closed";
            }

            String sqlDebt = """
                SELECT semester_id, (total_amount - paid_amount) AS debt
                FROM tuitions
                WHERE student_id = ? AND semester_id < ? AND total_amount > paid_amount
                ORDER BY semester_id
                LIMIT 1
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlDebt)) {
                ps.setString(1, studentId);
                ps.setString(2, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        c.rollback();
                        return String.format("Blocked: unpaid tuition debt in semester %s (%,d VND)",
                            rs.getString("semester_id"), rs.getLong("debt"));
                    }
                }
            }

            String sqlDup = """
                SELECT r.section_id
                FROM registrations r
                JOIN class_sections cs ON cs.section_id = r.section_id
                WHERE r.student_id = ? AND cs.course_id = ? AND cs.semester_id = ? AND r.status = 'REGISTERED'
                LIMIT 1
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlDup)) {
                ps.setString(1, studentId);
                ps.setString(2, courseId);
                ps.setString(3, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        c.rollback();
                        return "Already registered for course " + courseId + " in semester " + semesterId;
                    }
                }
            }

            String sqlPrereq = """
                SELECT cp.prereq_course_id
                FROM course_prerequisites cp
                WHERE cp.course_id = ?
                  AND NOT EXISTS (
                      SELECT 1
                      FROM registrations r
                      JOIN class_sections cs ON cs.section_id = r.section_id
                      JOIN grades g ON g.registration_id = r.registration_id
                      WHERE r.student_id = ?
                        AND cs.course_id = cp.prereq_course_id
                        AND r.status = 'REGISTERED'
                        AND g.status = 'LOCKED'
                        AND g.letter_grade IS NOT NULL
                        AND g.letter_grade <> 'F'
                  )
                ORDER BY cp.prereq_course_id
                """;
            List<String> missing = new ArrayList<>();
            try (PreparedStatement ps = c.prepareStatement(sqlPrereq)) {
                ps.setString(1, courseId);
                ps.setString(2, studentId);
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        missing.add(rs.getString(1));
                    }
                }
            }
            if (!missing.isEmpty()) {
                c.rollback();
                return "Missing prerequisite(s): " + String.join(", ", missing);
            }

            String sqlOverlap = """
                SELECT cs2.section_code, cs2.course_id, s2.day_of_week, s2.start_period, s2.end_period
                FROM schedules s1
                JOIN schedules s2 ON s1.day_of_week = s2.day_of_week
                                 AND s1.start_period <= s2.end_period
                                 AND s2.start_period <= s1.end_period
                JOIN registrations r ON r.section_id = s2.section_id
                JOIN class_sections cs2 ON cs2.section_id = s2.section_id
                WHERE s1.section_id = ?
                  AND r.student_id = ?
                  AND cs2.semester_id = ?
                  AND r.status = 'REGISTERED'
                LIMIT 1
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlOverlap)) {
                ps.setInt(1, sectionId);
                ps.setString(2, studentId);
                ps.setString(3, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        c.rollback();
                        return String.format("Timetable conflict with section %s (%s) on day %d P%d-P%d",
                            rs.getString("section_code"), rs.getString("course_id"),
                            rs.getInt("day_of_week"), rs.getInt("start_period"), rs.getInt("end_period"));
                    }
                }
            }

            int maxCredits;
            String academicStatus;
            String sqlStudent = "SELECT max_credits_allowed, academic_status FROM students WHERE student_id = ?";
            try (PreparedStatement ps = c.prepareStatement(sqlStudent)) {
                ps.setString(1, studentId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        c.rollback();
                        return "Student not found";
                    }
                    maxCredits = rs.getInt("max_credits_allowed");
                    academicStatus = rs.getString("academic_status");
                }
            }
            if ("DISMISSED".equals(academicStatus)) {
                c.rollback();
                return "Student is DISMISSED and cannot register";
            }

            int currentCredits;
            String sqlCredits = """
                SELECT COALESCE(SUM(c.credits), 0)
                FROM registrations r
                JOIN class_sections cs ON cs.section_id = r.section_id
                JOIN courses c ON c.course_id = cs.course_id
                WHERE r.student_id = ? AND cs.semester_id = ? AND r.status = 'REGISTERED'
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlCredits)) {
                ps.setString(1, studentId);
                ps.setString(2, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    currentCredits = rs.getInt(1);
                }
            }
            if (currentCredits + courseCredits > maxCredits) {
                c.rollback();
                return "Credit limit exceeded (" + (currentCredits + courseCredits) + "/" + maxCredits + ")";
            }

            int enrolled;
            String sqlCount = "SELECT fn_section_enrolled_count(?)";
            try (PreparedStatement ps = c.prepareStatement(sqlCount)) {
                ps.setInt(1, sectionId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    enrolled = rs.getInt(1);
                }
            }

            if (pause) {
                App.pause("Enrolled: " + enrolled + "/" + maxCapacity + ".");
            }

            if (enrolled >= maxCapacity) {
                c.rollback();
                return "Class section is full";
            }

            int regId;
            String sqlInsert = """
                INSERT INTO registrations (student_id, section_id, status)
                VALUES (?, ?, 'REGISTERED')
                RETURNING registration_id
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlInsert)) {
                ps.setString(1, studentId);
                ps.setInt(2, sectionId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    regId = rs.getInt(1);
                }
            }

            String sqlGrade = """
                INSERT INTO grades (registration_id, midterm_weight, final_weight, status)
                VALUES (?, ?, ?, 'DRAFT')
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlGrade)) {
                ps.setInt(1, regId);
                ps.setBigDecimal(2, midtermWeight);
                ps.setBigDecimal(3, finalWeight);
                ps.executeUpdate();
            }

            try (PreparedStatement ps = c.prepareStatement("SELECT fn_recalculate_tuition(?, ?)")) {
                ps.setString(1, studentId);
                ps.setString(2, semesterId);
                ps.executeQuery();
            }

            c.commit();
            return "Registered successfully (registration_id = " + regId + ")";
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public String dropClass(String studentId, int registrationId) throws SQLException {
        c.setAutoCommit(false);
        try {
            String semesterId;
            String regStatus;
            String gradeStatus;
            boolean inWindow;

            String sqlCheck = """
                SELECT cs.semester_id, r.status, g.status AS grade_status,
                       (CURRENT_TIMESTAMP BETWEEN s.reg_start AND s.reg_end) AS in_window
                FROM registrations r
                JOIN class_sections cs ON cs.section_id = r.section_id
                JOIN semesters s ON s.semester_id = cs.semester_id
                LEFT JOIN grades g ON g.registration_id = r.registration_id
                WHERE r.registration_id = ? AND r.student_id = ?
                FOR UPDATE OF r
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlCheck)) {
                ps.setInt(1, registrationId);
                ps.setString(2, studentId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        c.rollback();
                        return "Registration not found";
                    }
                    semesterId = rs.getString("semester_id");
                    regStatus = rs.getString("status");
                    gradeStatus = rs.getString("grade_status");
                    inWindow = rs.getBoolean("in_window");
                }
            }

            if (!"REGISTERED".equals(regStatus)) {
                c.rollback();
                return "Registration is not active (status=" + regStatus + ")";
            }
            if (!inWindow) {
                c.rollback();
                return "Registration period is closed";
            }
            if ("LOCKED".equals(gradeStatus)) {
                c.rollback();
                return "Cannot drop a course with locked grades";
            }

            try (PreparedStatement ps = c.prepareStatement("UPDATE registrations SET status = 'DROPPED' WHERE registration_id = ?")) {
                ps.setInt(1, registrationId);
                ps.executeUpdate();
            }

            try (PreparedStatement ps = c.prepareStatement("SELECT fn_recalculate_tuition(?, ?)")) {
                ps.setString(1, studentId);
                ps.setString(2, semesterId);
                ps.executeQuery();
            }

            c.commit();
            return "Dropped registration " + registrationId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public List<String> getStudentTimetable(String studentId, String semesterId) throws SQLException {
        String sql = """
            SELECT registration_id, section_id, section_code, course_id, course_name, credits,
                   room_id, lecturer_name, day_of_week, start_period, end_period
            FROM vw_student_timetable
            WHERE student_id = ? AND semester_id = ?
            ORDER BY day_of_week NULLS LAST, start_period NULLS LAST, section_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            ps.setString(2, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Integer dow = rs.getObject("day_of_week", Integer.class);
                    String slot = dow == null ? "TBA"
                        : dayName(dow) + " P" + rs.getInt("start_period") + "-P" + rs.getInt("end_period");
                    list.add(String.format("reg=%-4d | sec=%-4d (%s) | %-7s %-24s %dcr | %-11s | %-7s | %s",
                        rs.getInt("registration_id"),
                        rs.getInt("section_id"),
                        rs.getString("section_code"),
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("credits"),
                        slot,
                        rs.getString("room_id"),
                        rs.getString("lecturer_name")));
                }
            }
        }
        return list;
    }

    private static String dayName(int dow) {
        return switch (dow) {
            case 1 -> "Mon";
            case 2 -> "Tue";
            case 3 -> "Wed";
            case 4 -> "Thu";
            case 5 -> "Fri";
            case 6 -> "Sat";
            default -> "Sun";
        };
    }
}
