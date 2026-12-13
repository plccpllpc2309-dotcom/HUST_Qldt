import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

public class GradeDao {
    final Connection c;

    public GradeDao(Connection c) {
        this.c = c;
    }

    static GradeRecord toGrade(ResultSet rs) throws SQLException {
        return new GradeRecord(
            rs.getInt("grade_id"),
            rs.getInt("registration_id"),
            rs.getString("student_id"),
            rs.getString("student_name"),
            rs.getString("semester_id"),
            rs.getString("course_id"),
            rs.getString("course_name"),
            rs.getInt("credits"),
            rs.getBigDecimal("midterm_score"),
            rs.getBigDecimal("final_score"),
            rs.getBigDecimal("total_score"),
            rs.getString("letter_grade"),
            rs.getBigDecimal("grade_point"),
            rs.getString("grade_status")
        );
    }

    public List<String> getLecturerSchedule(String lecturerId, String semesterId) throws SQLException {
        String sql = """
            SELECT cs.section_id, cs.section_code, cs.course_id, c.course_name,
                   COALESCE(cs.room_id, 'TBA') AS room_id, cs.status,
                   sc.day_of_week, sc.start_period, sc.end_period,
                   (SELECT COUNT(*) FROM registrations r WHERE r.section_id = cs.section_id AND r.status = 'REGISTERED')::INT AS enrolled
            FROM class_sections cs
            JOIN courses c ON c.course_id = cs.course_id
            LEFT JOIN schedules sc ON sc.section_id = cs.section_id
            WHERE cs.lecturer_id = ? AND cs.semester_id = ?
            ORDER BY sc.day_of_week NULLS LAST, sc.start_period NULLS LAST, cs.section_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, lecturerId);
            ps.setString(2, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Integer dow = rs.getObject("day_of_week", Integer.class);
                    String slot = dow == null ? "TBA"
                        : "Day" + dow + " P" + rs.getInt("start_period") + "-P" + rs.getInt("end_period");
                    list.add(String.format("sec=%-4d (%s) | %-7s %-24s | %-11s | %-7s | enrolled=%d | %s",
                        rs.getInt("section_id"),
                        rs.getString("section_code"),
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        slot,
                        rs.getString("room_id"),
                        rs.getInt("enrolled"),
                        rs.getString("status")));
                }
            }
        }
        return list;
    }

    public List<GradeRecord> getSectionRoster(String lecturerId, int sectionId) throws SQLException {
        if (lecturerId != null) {
            String chk = "SELECT 1 FROM class_sections WHERE section_id = ? AND lecturer_id = ?";
            try (PreparedStatement ps = c.prepareStatement(chk)) {
                ps.setInt(1, sectionId);
                ps.setString(2, lecturerId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        return List.of();
                    }
                }
            }
        }
        String sql = """
            SELECT grade_id, registration_id, student_id, student_name, semester_id,
                   course_id, course_name, credits, midterm_score, final_score,
                   total_score, letter_grade, grade_point, grade_status
            FROM vw_student_transcript
            WHERE section_id = ?
            ORDER BY student_id
            """;
        List<GradeRecord> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, sectionId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toGrade(rs));
                }
            }
        }
        return list;
    }

    public String enterGrade(String lecturerId, int gradeId, BigDecimal midtermScore, BigDecimal finalScore) throws SQLException {
        String chk = """
            SELECT g.status
            FROM grades g
            JOIN registrations r ON r.registration_id = g.registration_id
            JOIN class_sections cs ON cs.section_id = r.section_id
            WHERE g.grade_id = ? AND cs.lecturer_id = ? AND r.status = 'REGISTERED'
            """;
        try (PreparedStatement ps = c.prepareStatement(chk)) {
            ps.setInt(1, gradeId);
            ps.setString(2, lecturerId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return "Grade not found in your assigned sections";
                }
            }
        }

        String sql = """
            UPDATE grades
            SET midterm_score = ?, final_score = ?, status = 'DRAFT'
            WHERE grade_id = ?
            RETURNING total_score, letter_grade, grade_point
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setBigDecimal(1, midtermScore);
            ps.setBigDecimal(2, finalScore);
            ps.setInt(3, gradeId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return String.format("Saved grade %d -> total=%s letter=%s gp=%s",
                    gradeId, rs.getBigDecimal("total_score"), rs.getString("letter_grade"), rs.getBigDecimal("grade_point"));
            }
        }
    }

    public String submitSectionGrades(String lecturerId, int sectionId) throws SQLException {
        c.setAutoCommit(false);
        try {
            String chkOwner = "SELECT 1 FROM class_sections WHERE section_id = ? AND lecturer_id = ?";
            try (PreparedStatement ps = c.prepareStatement(chkOwner)) {
                ps.setInt(1, sectionId);
                ps.setString(2, lecturerId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        c.rollback();
                        return "Section not found or not assigned to you";
                    }
                }
            }

            String chkMissing = """
                SELECT COUNT(*)
                FROM grades g
                JOIN registrations r ON r.registration_id = g.registration_id
                WHERE r.section_id = ? AND r.status = 'REGISTERED'
                  AND (g.midterm_score IS NULL OR g.final_score IS NULL)
                """;
            try (PreparedStatement ps = c.prepareStatement(chkMissing)) {
                ps.setInt(1, sectionId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    int missing = rs.getInt(1);
                    if (missing > 0) {
                        c.rollback();
                        return "Cannot submit: " + missing + " student(s) missing scores";
                    }
                }
            }

            String sql = """
                UPDATE grades g
                SET status = 'SUBMITTED'
                FROM registrations r
                WHERE g.registration_id = r.registration_id
                  AND r.section_id = ?
                  AND r.status = 'REGISTERED'
                  AND g.status = 'DRAFT'
                """;
            int updated;
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setInt(1, sectionId);
                updated = ps.executeUpdate();
            }
            c.commit();
            return "Submitted " + updated + " grade(s) for section " + sectionId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public String approveAndLockGrades(int sectionId, int approverUserId) throws SQLException {
        c.setAutoCommit(false);
        try {
            String chkMissing = """
                SELECT COUNT(*)
                FROM grades g
                JOIN registrations r ON r.registration_id = g.registration_id
                WHERE r.section_id = ? AND r.status = 'REGISTERED'
                  AND (g.midterm_score IS NULL OR g.final_score IS NULL)
                """;
            try (PreparedStatement ps = c.prepareStatement(chkMissing)) {
                ps.setInt(1, sectionId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    int missing = rs.getInt(1);
                    if (missing > 0) {
                        c.rollback();
                        return "Cannot lock: " + missing + " student(s) missing midterm or final score";
                    }
                }
            }

            String sql = """
                UPDATE grades g
                SET status = 'LOCKED', locked_by = ?, locked_at = CURRENT_TIMESTAMP
                FROM registrations r
                WHERE g.registration_id = r.registration_id
                  AND r.section_id = ?
                  AND r.status = 'REGISTERED'
                  AND g.status <> 'LOCKED'
                """;
            int locked;
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setInt(1, approverUserId);
                ps.setInt(2, sectionId);
                locked = ps.executeUpdate();
            }
            c.commit();
            return "Approved and locked " + locked + " grade(s) for section " + sectionId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public String unlockGradeAuthorized(int gradeId) throws SQLException {
        c.setAutoCommit(false);
        try {
            try (PreparedStatement ps = c.prepareStatement("SELECT set_config('app.allow_locked_grade_edit', 'true', true)")) {
                ps.executeQuery();
            }
            String sql = """
                UPDATE grades
                SET status = 'DRAFT', locked_by = NULL, locked_at = NULL
                WHERE grade_id = ? AND status = 'LOCKED'
                """;
            int rows;
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setInt(1, gradeId);
                rows = ps.executeUpdate();
            }
            c.commit();
            return rows == 0 ? "Locked grade not found" : "Authorized unlock completed for grade " + gradeId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public boolean hasUnpaidTuition(String studentId, String semesterId) throws SQLException {
        String sql = """
            SELECT 1 FROM tuitions
            WHERE student_id = ? AND semester_id = ? AND total_amount > paid_amount
            LIMIT 1
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            ps.setString(2, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }

    public List<GradeRecord> getStudentGrades(String studentId, String semesterId) throws SQLException {
        String sql = """
            SELECT grade_id, registration_id, student_id, student_name, semester_id,
                   course_id, course_name, credits, midterm_score, final_score,
                   total_score, letter_grade, grade_point, grade_status
            FROM vw_student_transcript
            WHERE student_id = ? AND semester_id = ?
            ORDER BY course_id
            """;
        List<GradeRecord> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            ps.setString(2, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toGrade(rs));
                }
            }
        }
        return list;
    }

    public String getStudentGpaAndCpa(String studentId, String semesterId) throws SQLException {
        String gpaLine = "Semester " + semesterId + " GPA: N/A (no locked grades)";
        String sqlGpa = """
            SELECT gpa, total_credits, passed_credits, failed_credits
            FROM vw_student_gpa
            WHERE student_id = ? AND semester_id = ?
            """;
        try (PreparedStatement ps = c.prepareStatement(sqlGpa)) {
            ps.setString(1, studentId);
            ps.setString(2, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    gpaLine = String.format("Semester %s GPA: %.2f (passed=%dcr, failed=%dcr, total=%dcr)",
                        semesterId, rs.getBigDecimal("gpa"), rs.getInt("passed_credits"),
                        rs.getInt("failed_credits"), rs.getInt("total_credits"));
                }
            }
        }

        String cpaLine = "CPA: N/A";
        String sqlCpa = """
            SELECT cpa, accumulated_credits, failed_credits, academic_status, max_credits_allowed
            FROM vw_student_cpa
            WHERE student_id = ?
            """;
        try (PreparedStatement ps = c.prepareStatement(sqlCpa)) {
            ps.setString(1, studentId);
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    cpaLine = String.format("Cumulative CPA: %.2f | accumulated=%dcr | debt=%dcr | status=%s (limit=%dcr)",
                        rs.getBigDecimal("cpa"), rs.getInt("accumulated_credits"),
                        rs.getInt("failed_credits"), rs.getString("academic_status"),
                        rs.getInt("max_credits_allowed"));
                }
            }
        }
        return gpaLine + "\n" + cpaLine;
    }

    public List<String> evaluateAcademicWarnings(String semesterId) throws SQLException {
        c.setAutoCommit(false);
        List<String> results = new ArrayList<>();
        try {
            int updated;
            try (PreparedStatement ps = c.prepareStatement("SELECT fn_evaluate_academic_warnings(?)")) {
                ps.setString(1, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    updated = rs.getInt(1);
                }
            }
            results.add("Evaluated " + updated + " student(s) for semester " + semesterId + ":");
            String sql = """
                SELECT student_id, student_name, cpa, accumulated_credits, failed_credits, academic_status, max_credits_allowed
                FROM vw_student_cpa
                ORDER BY failed_credits DESC, student_id
                """;
            try (PreparedStatement ps = c.prepareStatement(sql);
                 ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    results.add(String.format("%-10s %-20s CPA=%.2f acc=%2dcr debt=%2dcr -> %-10s (max=%dcr)",
                        rs.getString("student_id"),
                        rs.getString("student_name"),
                        rs.getBigDecimal("cpa"),
                        rs.getInt("accumulated_credits"),
                        rs.getInt("failed_credits"),
                        rs.getString("academic_status"),
                        rs.getInt("max_credits_allowed")));
                }
            }
            c.commit();
            return results;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public List<String> getGradeDistribution(String semesterId) throws SQLException {
        String sql = """
            SELECT course_id, course_name, total_graded,
                   a_plus_cnt, a_cnt, b_plus_cnt, b_cnt, c_plus_cnt, c_cnt, d_plus_cnt, d_cnt, f_cnt, avg_score
            FROM vw_grade_distribution
            WHERE semester_id = ?
            ORDER BY course_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("%-7s %-24s n=%-2d avg=%-4s | A+:%d A:%d B+:%d B:%d C+:%d C:%d D+:%d D:%d F:%d",
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("total_graded"),
                        rs.getBigDecimal("avg_score"),
                        rs.getInt("a_plus_cnt"), rs.getInt("a_cnt"),
                        rs.getInt("b_plus_cnt"), rs.getInt("b_cnt"),
                        rs.getInt("c_plus_cnt"), rs.getInt("c_cnt"),
                        rs.getInt("d_plus_cnt"), rs.getInt("d_cnt"),
                        rs.getInt("f_cnt")));
                }
            }
        }
        return list;
    }
}
