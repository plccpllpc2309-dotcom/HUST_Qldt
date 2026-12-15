import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

public class FinanceDao {
    final Connection c;

    public FinanceDao(Connection c) {
        this.c = c;
    }

    static TuitionSummary toSummary(ResultSet rs) throws SQLException {
        return new TuitionSummary(
            rs.getInt("tuition_id"),
            rs.getString("student_id"),
            rs.getString("student_name"),
            rs.getString("semester_id"),
            rs.getInt("total_credits"),
            rs.getLong("rate_per_credit"),
            rs.getLong("total_amount"),
            rs.getLong("paid_amount"),
            rs.getLong("remaining_debt"),
            rs.getString("status")
        );
    }

    public String updateTuitionRate(String semesterId, long ratePerCredit) throws SQLException {
        String sql = "UPDATE semesters SET tuition_per_credit = ? WHERE semester_id = ?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setLong(1, ratePerCredit);
            ps.setString(2, semesterId);
            int rows = ps.executeUpdate();
            return rows == 0 ? "Semester not found" : String.format("Updated rate for %s to %,d VND/credit", semesterId, ratePerCredit);
        }
    }

    public String recalculateSemesterTuition(String semesterId) throws SQLException {
        c.setAutoCommit(false);
        try {
            List<String> students = new ArrayList<>();
            String sqlStudents = """
                SELECT DISTINCT student_id FROM (
                    SELECT r.student_id
                    FROM registrations r
                    JOIN class_sections cs ON cs.section_id = r.section_id
                    WHERE cs.semester_id = ?
                    UNION
                    SELECT student_id FROM tuitions WHERE semester_id = ?
                ) s
                ORDER BY student_id
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlStudents)) {
                ps.setString(1, semesterId);
                ps.setString(2, semesterId);
                try (ResultSet rs = ps.executeQuery()) {
                    while (rs.next()) {
                        students.add(rs.getString(1));
                    }
                }
            }

            try (PreparedStatement ps = c.prepareStatement("SELECT fn_recalculate_tuition(?, ?)")) {
                for (String sid : students) {
                    ps.setString(1, sid);
                    ps.setString(2, semesterId);
                    ps.executeQuery();
                }
            }
            c.commit();
            return "Recalculated tuition for " + students.size() + " student(s) in semester " + semesterId;
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public List<TuitionSummary> listTuitionDebts(String semesterId, boolean unpaidOnly) throws SQLException {
        String sql = unpaidOnly
            ? """
              SELECT tuition_id, student_id, student_name, semester_id, total_credits,
                     rate_per_credit, total_amount, paid_amount, remaining_debt, status
              FROM vw_tuition_debt
              WHERE semester_id = ? AND remaining_debt > 0
              ORDER BY remaining_debt DESC, student_id
              """
            : """
              SELECT tuition_id, student_id, student_name, semester_id, total_credits,
                     rate_per_credit, total_amount, paid_amount, remaining_debt, status
              FROM vw_tuition_debt
              WHERE semester_id = ?
              ORDER BY remaining_debt DESC, student_id
              """;
        List<TuitionSummary> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toSummary(rs));
                }
            }
        }
        return list;
    }

    public String recordPayment(int tuitionId, long amount, String method, int recordedBy, String note) throws SQLException {
        if (amount <= 0) {
            return "Payment amount must be positive";
        }
        c.setAutoCommit(false);
        try {
            long totalAmount;
            long paidAmount;
            String sqlLock = "SELECT total_amount, paid_amount FROM tuitions WHERE tuition_id = ? FOR UPDATE";
            try (PreparedStatement ps = c.prepareStatement(sqlLock)) {
                ps.setInt(1, tuitionId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) {
                        c.rollback();
                        return "Tuition invoice not found";
                    }
                    totalAmount = rs.getLong("total_amount");
                    paidAmount = rs.getLong("paid_amount");
                }
            }

            long remaining = totalAmount - paidAmount;
            if (amount > remaining) {
                c.rollback();
                return String.format("Payment exceeds remaining debt (%,d VND)", remaining);
            }

            int paymentId;
            String sqlInsert = """
                INSERT INTO payments (tuition_id, amount, payment_method, recorded_by, note)
                VALUES (?, ?, ?, ?, ?)
                RETURNING payment_id
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlInsert)) {
                ps.setInt(1, tuitionId);
                ps.setLong(2, amount);
                ps.setString(3, method);
                ps.setInt(4, recordedBy);
                ps.setString(5, note);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    paymentId = rs.getInt(1);
                }
            }

            String sqlUpdate = """
                UPDATE tuitions
                SET paid_amount = paid_amount + ?,
                    status = CASE
                        WHEN paid_amount + ? >= total_amount THEN 'PAID'
                        ELSE 'PARTIAL'
                    END
                WHERE tuition_id = ?
                """;
            try (PreparedStatement ps = c.prepareStatement(sqlUpdate)) {
                ps.setLong(1, amount);
                ps.setLong(2, amount);
                ps.setInt(3, tuitionId);
                ps.executeUpdate();
            }

            c.commit();
            return String.format("Recorded payment #%d (%,d VND). Remaining debt: %,d VND",
                paymentId, amount, remaining - amount);
        } catch (SQLException e) {
            c.rollback();
            throw e;
        } finally {
            c.setAutoCommit(true);
        }
    }

    public List<TuitionSummary> getStudentTuitions(String studentId) throws SQLException {
        String sql = """
            SELECT tuition_id, student_id, student_name, semester_id, total_credits,
                   rate_per_credit, total_amount, paid_amount, remaining_debt, status
            FROM vw_tuition_debt
            WHERE student_id = ?
            ORDER BY semester_id DESC
            """;
        List<TuitionSummary> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(toSummary(rs));
                }
            }
        }
        return list;
    }

    public List<String> getStudentPayments(String studentId) throws SQLException {
        String sql = """
            SELECT p.payment_id, t.semester_id, p.amount, p.payment_method, p.paid_at, COALESCE(p.note, '') AS note
            FROM payments p
            JOIN tuitions t ON t.tuition_id = p.tuition_id
            WHERE t.student_id = ?
            ORDER BY p.paid_at DESC, p.payment_id DESC
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, studentId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(String.format("pay#%-4d | sem=%-6s | %,11d VND | %-13s | %s | %s",
                        rs.getInt("payment_id"),
                        rs.getString("semester_id"),
                        rs.getLong("amount"),
                        rs.getString("payment_method"),
                        rs.getObject("paid_at", LocalDateTime.class),
                        rs.getString("note")));
                }
            }
        }
        return list;
    }

    public String getFinanceReport(String semesterId) throws SQLException {
        String sql = """
            SELECT COUNT(*)::INT AS students_cnt,
                   COUNT(*) FILTER (WHERE status = 'PAID')::INT AS paid_cnt,
                   COUNT(*) FILTER (WHERE status = 'PARTIAL')::INT AS partial_cnt,
                   COUNT(*) FILTER (WHERE status = 'UNPAID')::INT AS unpaid_cnt,
                   COALESCE(SUM(total_amount), 0)::BIGINT AS total_billed,
                   COALESCE(SUM(paid_amount), 0)::BIGINT AS total_collected,
                   COALESCE(SUM(total_amount - paid_amount), 0)::BIGINT AS total_debt
            FROM tuitions
            WHERE semester_id = ?
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, semesterId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return String.format(
                    "Semester %s Finance Report: students=%d (PAID=%d, PARTIAL=%d, UNPAID=%d) | billed=%,d VND | collected=%,d VND | debt=%,d VND",
                    semesterId, rs.getInt("students_cnt"), rs.getInt("paid_cnt"),
                    rs.getInt("partial_cnt"), rs.getInt("unpaid_cnt"),
                    rs.getLong("total_billed"), rs.getLong("total_collected"), rs.getLong("total_debt"));
            }
        }
    }
}
