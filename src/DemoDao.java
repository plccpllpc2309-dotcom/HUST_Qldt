import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

public class DemoDao {
    final Connection c;

    public DemoDao(Connection c) {
        this.c = c;
    }

    public List<String> databaseScaleSummary() throws SQLException {
        String sql = "SELECT tbl, cnt FROM fn_demo_scale_summary()";
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(String.format("%-16s : %,d row(s)",
                    rs.getString("tbl"), rs.getLong("cnt")));
            }
        }
        return list;
    }

    public List<String> topOpenSections(String semesterId) throws SQLException {
        String sql = """
            SELECT section_id, section_code, course_id, course_name,
                   enrolled_count, max_capacity, remaining_slots, schedule_text
            FROM vw_open_sections
            WHERE semester_id = ?
            ORDER BY section_id
            LIMIT 12
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("sec=%-3d (%s) | %-6s %-34s | %2d/%-2d (left=%2d) | %s",
                        rs.getInt("section_id"),
                        rs.getString("section_code"),
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("enrolled_count"),
                        rs.getInt("max_capacity"),
                        rs.getInt("remaining_slots"),
                        rs.getString("schedule_text")));
                }
            }
        }
        return list;
    }

    public List<String> topStudentsByCpa(int limit) throws SQLException {
        String sql = """
            SELECT student_id, student_name, program_code,
                   accumulated_credits, failed_credits, cpa, academic_status
            FROM fn_demo_top_cpa(?)
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, limit);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("%-10s %-20s %-6s | acc=%2dcr debt=%2dcr | CPA=%.2f | %s",
                        rs.getString("student_id"),
                        rs.getString("student_name"),
                        rs.getString("program_code"),
                        rs.getInt("accumulated_credits"),
                        rs.getInt("failed_credits"),
                        rs.getBigDecimal("cpa"),
                        rs.getString("academic_status")));
                }
            }
        }
        return list;
    }

    public List<String> courseGradeDistribution(String semesterId) throws SQLException {
        String sql = """
            SELECT course_id, course_name, total_graded, avg_score,
                   a_total, b_total, c_total, d_total, f_cnt
            FROM fn_demo_grade_distribution(?)
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("%-7s %-34s n=%3d avg=%-4s | A:%2d B:%2d C:%2d D:%2d F:%2d",
                        rs.getString("course_id"),
                        rs.getString("course_name"),
                        rs.getInt("total_graded"),
                        rs.getBigDecimal("avg_score"),
                        rs.getInt("a_total"),
                        rs.getInt("b_total"),
                        rs.getInt("c_total"),
                        rs.getInt("d_total"),
                        rs.getInt("f_cnt")));
                }
            }
        }
        return list;
    }

    public List<String> semesterTuitionOverview(String semesterId) throws SQLException {
        String sql = """
            SELECT program_code, invoices, billed, collected, debt
            FROM fn_demo_tuition_overview(?)
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("%-6s | invoices=%3d | billed=%,14d | collected=%,14d | debt=%,13d VND",
                        rs.getString("program_code"),
                        rs.getInt("invoices"),
                        rs.getLong("billed"),
                        rs.getLong("collected"),
                        rs.getLong("debt")));
                }
            }
        }
        return list;
    }
}
