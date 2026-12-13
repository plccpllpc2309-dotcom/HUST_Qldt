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
            SELECT u.user_id, u.username, u.full_name, r.role_name,
                   s.student_id, l.lecturer_id
            FROM user_accounts u
            JOIN roles r ON r.role_id = u.role_id
            LEFT JOIN students s ON s.user_id = u.user_id
            LEFT JOIN lecturers l ON l.user_id = u.user_id
            WHERE u.username = ?
              AND u.password_hash = ?
              AND u.is_active = TRUE
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, username);
            ps.setString(2, sha256(password));
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return null;
                }
                UserSession session = new UserSession(
                    rs.getInt("user_id"),
                    rs.getString("username"),
                    rs.getString("full_name"),
                    rs.getString("role_name"),
                    rs.getString("student_id"),
                    rs.getString("lecturer_id")
                );
                bindSessionUser(session.userId());
                return session;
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
        try (PreparedStatement ps = c.prepareStatement("SELECT set_config('app.current_user_id', '', false)")) {
            ps.executeQuery();
        }
    }
}
