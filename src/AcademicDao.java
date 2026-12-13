import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.Date;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;

public class AcademicDao {
    final Connection c;

    private static final Map<String, String> SORT_COLUMNS = Map.of(
        "section_id", "cs.section_id",
        "course_id", "cs.course_id",
        "section_code", "cs.section_code",
        "status", "cs.status"
    );

    public AcademicDao(Connection c) {
        this.c = c;
    }

    public List<Course> searchCourses(String keyword) throws SQLException {
        String sql = """
            SELECT course_id, course_name, faculty_id, credits, midterm_weight, final_weight
            FROM courses
            WHERE course_id ILIKE ? OR course_name ILIKE ?
            ORDER BY course_id
            LIMIT 30
            """;
        List<Course> list = new ArrayList<>();
        String pattern = "%" + keyword + "%";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, pattern);
            ps.setString(2, pattern);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(new Course(
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("faculty_id"),
                        rs.getInt("credits"),
                        rs.getBigDecimal("midterm_weight"),
                        rs.getBigDecimal("final_weight")
                    ));
                }
            }
        }
        return list;
    }

    public String createCourse(String courseId, String courseName, int facultyId, int credits,
                               BigDecimal midtermWeight, BigDecimal finalWeight) throws SQLException {
        String sql = """
            INSERT INTO courses (course_id, course_name, faculty_id, credits, midterm_weight, final_weight)
            VALUES (?, ?, ?, ?, ?, ?)
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, courseId);
            ps.setString(2, courseName);
            ps.setInt(3, facultyId);
            ps.setInt(4, credits);
            ps.setBigDecimal(5, midtermWeight);
            ps.setBigDecimal(6, finalWeight);
            ps.executeUpdate();
            return "Created course " + courseId;
        }
    }

    public String addPrerequisite(String courseId, String prereqCourseId) throws SQLException {
        String sql = "INSERT INTO course_prerequisites (course_id, prereq_course_id) VALUES (?, ?)";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, courseId);
            ps.setString(2, prereqCourseId);
            ps.executeUpdate();
            return "Added prerequisite " + prereqCourseId + " -> " + courseId;
        }
    }

    public List<String> listPrerequisites(String courseId) throws SQLException {
        String sql = """
            SELECT cp.prereq_course_id, c.course_name
            FROM course_prerequisites cp
            JOIN courses c ON c.course_id = cp.prereq_course_id
            WHERE cp.course_id = ?
            ORDER BY cp.prereq_course_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, courseId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(rs.getString("prereq_course_id") + " - " + rs.getString("course_name"));
                }
            }
        }
        return list;
    }

    public List<String> listSemesters() throws SQLException {
        String sql = """
            SELECT semester_id, semester_name, start_date, end_date, reg_start, reg_end, tuition_per_credit, is_current
            FROM semesters
            ORDER BY semester_id DESC
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(String.format("%-6s %-16s %s..%s | reg: %s..%s | %,d VND/cr%s",
                    rs.getString("semester_id"),
                    rs.getString("semester_name"),
                    rs.getObject("start_date", LocalDate.class),
                    rs.getObject("end_date", LocalDate.class),
                    rs.getObject("reg_start", LocalDateTime.class).toLocalDate(),
                    rs.getObject("reg_end", LocalDateTime.class).toLocalDate(),
                    rs.getLong("tuition_per_credit"),
                    rs.getBoolean("is_current") ? " [CURRENT]" : ""));
            }
        }
        return list;
    }

    public String createSemester(String semesterId, String name, LocalDate startDate, LocalDate endDate,
                                 LocalDateTime regStart, LocalDateTime regEnd, long tuitionPerCredit,
                                 boolean isCurrent) throws SQLException {
        c.setAutoCommit(false);
        try {
            if (isCurrent) {
                try (PreparedStatement ps = c.prepareStatement("UPDATE semesters SET is_current = FALSE WHERE is_current = TRUE")) {
                    ps.executeUpdate();
                }
            }
            String sql = """
                INSERT INTO semesters (semester_id, semester_name, start_date, end_date, reg_start, reg_end, tuition_per_credit, is_current)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """;
            try (PreparedStatement ps = c.prepareStatement(sql)) {
                ps.setString(1, semesterId);
                ps.setString(2, name);
                ps.setDate(3, Date.valueOf(startDate));
                ps.setDate(4, Date.valueOf(endDate));
                ps.setTimestamp(5, Timestamp.valueOf(regStart));
                ps.setTimestamp(6, Timestamp.valueOf(regEnd));
                ps.setLong(7, tuitionPerCredit);
                ps.setBoolean(8, isCurrent);
                ps.executeUpdate();
            }
            c.commit();
            return "Created semester " + semesterId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public String updateRegistrationWindow(String semesterId, LocalDateTime regStart, LocalDateTime regEnd) throws SQLException {
        String sql = "UPDATE semesters SET reg_start = ?, reg_end = ? WHERE semester_id = ?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setTimestamp(1, Timestamp.valueOf(regStart));
            ps.setTimestamp(2, Timestamp.valueOf(regEnd));
            ps.setString(3, semesterId);
            int rows = ps.executeUpdate();
            return rows == 0 ? "Semester not found" : "Updated registration window for " + semesterId;
        }
    }

    public String openClassSection(String sectionCode, String courseId, String semesterId,
                                   String lecturerId, String roomId, int maxCapacity, int minCapacity) throws SQLException {
        String sql = """
            INSERT INTO class_sections (section_code, course_id, semester_id, lecturer_id, room_id, max_capacity, min_capacity, status)
            VALUES (?, ?, ?, ?, ?, ?, ?, 'OPEN')
            RETURNING section_id
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, sectionCode);
            ps.setString(2, courseId);
            ps.setString(3, semesterId);
            ps.setString(4, lecturerId.isEmpty() ? null : lecturerId);
            ps.setString(5, roomId.isEmpty() ? null : roomId);
            ps.setInt(6, maxCapacity);
            ps.setInt(7, minCapacity);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return "Opened class section (section_id = " + rs.getInt(1) + ")";
            }
        }
    }

    public String updateSectionAssignment(int sectionId, String lecturerId, String roomId) throws SQLException {
        String sql = "UPDATE class_sections SET lecturer_id = ?, room_id = ? WHERE section_id = ?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, lecturerId.isEmpty() ? null : lecturerId);
            ps.setString(2, roomId.isEmpty() ? null : roomId);
            ps.setInt(3, sectionId);
            int rows = ps.executeUpdate();
            return rows == 0 ? "Section not found" : "Updated assignment for section " + sectionId;
        }
    }

    public String assignSectionSchedule(int sectionId, int dayOfWeek, int startPeriod, int endPeriod) throws SQLException {
        String sql = """
            INSERT INTO schedules (section_id, day_of_week, start_period, end_period)
            VALUES (?, ?, ?, ?)
            RETURNING schedule_id
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, sectionId);
            ps.setInt(2, dayOfWeek);
            ps.setInt(3, startPeriod);
            ps.setInt(4, endPeriod);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return "Added schedule slot (schedule_id = " + rs.getInt(1) + ")";
            }
        }
    }

    public List<String> cancelUnderEnrolledSections(String semesterId) throws SQLException {
        c.setAutoCommit(false);
        List<String> cancelled = new ArrayList<>();
        try {
            List<int[]> targets = new ArrayList<>();
            List<String> codes = new ArrayList<>();
            String sqlLock = """
                SELECT section_id, section_code, min_capacity
                FROM class_sections
                WHERE semester_id = ? AND status = 'OPEN'
                ORDER BY section_id
                FOR UPDATE
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlLock)) {
                ps.setString(1, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        targets.add(new int[]{rs.getInt("section_id"), rs.getInt("min_capacity")});
                        codes.add(rs.getString("section_code"));
                    }
                }
            }

            String sqlCount = "SELECT COUNT(*) FROM registrations WHERE section_id = ? AND status = 'REGISTERED'";
            String sqlStudents = "SELECT DISTINCT student_id FROM registrations WHERE section_id = ? AND status = 'REGISTERED'";
            String sqlCancelSec = "UPDATE class_sections SET status = 'CANCELLED' WHERE section_id = ?";
            String sqlCancelReg = "UPDATE registrations SET status = 'CANCELLED' WHERE section_id = ? AND status = 'REGISTERED'";
            String sqlRecalc = "SELECT fn_recalculate_tuition(?, ?)";

            for (int i = 0; i < targets.size(); i++) {
                int secId = targets.get(i)[0];
                int minCap = targets.get(i)[1];
                int enrolled;
                try (PreparedStatement ps = c.prepareStatement(sqlCount)) {
                    ps.setInt(1, secId);
                    try (ResultSet rs = ps.executeQuery()) {
                        rs.next();
                        enrolled = rs.getInt(1);
                    }
                }
                if (enrolled < minCap) {
                    List<String> affectedStudents = new ArrayList<>();
                    try (PreparedStatement ps = c.prepareStatement(sqlStudents)) {
                        ps.setInt(1, secId);
                        try (ResultSet rs = ps.executeQuery()) {
                            while (rs.next()) {
                                affectedStudents.add(rs.getString(1));
                            }
                        }
                    }
                    try (PreparedStatement ps = c.prepareStatement(sqlCancelSec)) {
                        ps.setInt(1, secId);
                        ps.executeUpdate();
                    }
                    try (PreparedStatement ps = c.prepareStatement(sqlCancelReg)) {
                        ps.setInt(1, secId);
                        ps.executeUpdate();
                    }
                    for (String sid : affectedStudents) {
                        try (PreparedStatement ps = c.prepareStatement(sqlRecalc)) {
                            ps.setString(1, sid);
                            ps.setString(2, semesterId);
                            ps.executeQuery();
                        }
                    }
                    cancelled.add("Section " + secId + " (" + codes.get(i) + ") cancelled: " + enrolled + "/" + minCap + " enrolled");
                }
            }
            c.commit();
            return cancelled;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public List<ClassSection> listAllSections(String semesterId, String sortBy, int page, int pageSize) throws SQLException {
        if (page < 1 || pageSize <= 0) {
            throw new IllegalArgumentException("Invalid page or pageSize");
        }
        String orderExpr = SORT_COLUMNS.getOrDefault(sortBy, "cs.section_id");
        String sql = """
            SELECT cs.section_id, cs.section_code, cs.semester_id, cs.course_id, c.course_name, c.credits,
                   COALESCE(u.full_name, 'TBA') AS lecturer_name,
                   COALESCE(cs.room_id, 'TBA') AS room_id,
                   (SELECT COUNT(*) FROM registrations r WHERE r.section_id = cs.section_id AND r.status = 'REGISTERED')::INT AS enrolled_count,
                   cs.max_capacity,
                   COALESCE((
                       SELECT STRING_AGG(
                           CASE sc.day_of_week
                               WHEN 1 THEN 'Mon' WHEN 2 THEN 'Tue' WHEN 3 THEN 'Wed'
                               WHEN 4 THEN 'Thu' WHEN 5 THEN 'Fri' WHEN 6 THEN 'Sat' ELSE 'Sun'
                           END || ' P' || sc.start_period || '-P' || sc.end_period,
                           ', ' ORDER BY sc.day_of_week, sc.start_period
                       )
                       FROM schedules sc WHERE sc.section_id = cs.section_id
                   ), 'TBA') AS schedule_text,
                   cs.status
            FROM class_sections cs
            JOIN courses c ON c.course_id = cs.course_id
            LEFT JOIN lecturers l ON l.lecturer_id = cs.lecturer_id
            LEFT JOIN user_accounts u ON u.user_id = l.user_id
            WHERE cs.semester_id = ?
            ORDER BY
            """ + " " + orderExpr + ", cs.section_id LIMIT ? OFFSET ?";
        List<ClassSection> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            ps.setInt(2, pageSize);
            ps.setInt(3, (page - 1) * pageSize);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(new ClassSection(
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
                    ));
                }
            }
        }
        return list;
    }
}
