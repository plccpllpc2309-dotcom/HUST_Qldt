import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

public class AuthDao {
    final Connection c;

    public AuthDao(Connection c) {
        this.c = c;
    }

    public static String sha256(String input) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] hash = md.digest(input.getBytes(StandardCharsets.UTF_8));
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) {
                sb.append(String.format("%02x", b));
            }
            return sb.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    public UserSession login(String username, String password) throws SQLException {
        String sql = """
            SELECT user_id, username, full_name, role_name, student_id, lecturer_id
            FROM fn_authenticate_user(?, ?)
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, username);
            ps.setString(2, sha256(password));
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return null;
                }
                return new UserSession(
                    rs.getInt("user_id"),
                    rs.getString("username"),
                    rs.getString("full_name"),
                    rs.getString("role_name"),
                    rs.getString("student_id"),
                    rs.getString("lecturer_id")
                );
            }
        }
    }

    public static void bindRoleContext(Connection conn, UserSession session) throws SQLException {
        String sql = """
            SELECT set_config('app.current_user_id', ?, false),
                   set_config('app.current_student_id', ?, false),
                   set_config('app.current_lecturer_id', ?, false)
            """;
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, String.valueOf(session.userId()));
            ps.setString(2, session.studentId() == null ? "" : session.studentId());
            ps.setString(3, session.lecturerId() == null ? "" : session.lecturerId());
            ps.executeQuery();
        }
    }

    public static void bindConsoleContext(Connection conn, String studentId, String lecturerId) throws SQLException {
        String sql = """
            SELECT set_config('app.current_student_id', ?, false),
                   set_config('app.current_lecturer_id', ?, false),
                   set_config('app.current_user_id', '', false)
            """;
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, studentId == null ? "" : studentId);
            ps.setString(2, lecturerId == null ? "" : lecturerId);
            ps.executeQuery();
        }
        if (studentId != null && !studentId.isBlank()) {
            try (PreparedStatement ps = conn.prepareStatement("SELECT user_id FROM students WHERE student_id = ?")) {
                ps.setString(1, studentId.trim());
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        try (PreparedStatement ps2 = conn.prepareStatement("SELECT set_config('app.current_user_id', ?, false)")) {
                            ps2.setString(1, String.valueOf(rs.getInt(1)));
                            ps2.executeQuery();
                        }
                    }
                }
            }
        }
    }

    public void bindSessionUser(int userId) throws SQLException {
        try (PreparedStatement ps = c.prepareStatement("SELECT set_config('app.current_user_id', ?, false)")) {
            ps.setString(1, String.valueOf(userId));
            ps.executeQuery();
        }
    }

    public void clearSessionUser() throws SQLException {
        try (PreparedStatement ps = c.prepareStatement(
            "SELECT set_config('app.current_user_id', '', false), set_config('app.current_student_id', '', false), set_config('app.current_lecturer_id', '', false)")) {
            ps.executeQuery();
        }
    }
}
