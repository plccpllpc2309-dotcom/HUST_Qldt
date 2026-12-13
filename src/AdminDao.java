import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

public class AdminDao {
    final Connection c;

    public AdminDao(Connection c) {
        this.c = c;
    }

    public List<String> listRoles() throws SQLException {
        String sql = "SELECT role_id, role_name, COALESCE(description, '') AS description FROM roles ORDER BY role_id";
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(String.format("%2d | %-18s | %s",
                    rs.getInt("role_id"), rs.getString("role_name"), rs.getString("description")));
            }
        }
        return list;
    }

    public List<String> listUsers() throws SQLException {
        String sql = """
            SELECT u.user_id, u.username, u.full_name, u.email, r.role_name, u.is_active
            FROM user_accounts u
            JOIN roles r ON r.role_id = u.role_id
            ORDER BY u.user_id
            """;
        List<String> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                list.add(String.format("%3d | %-12s | %-22s | %-16s | %-8s | %s",
                    rs.getInt("user_id"),
                    rs.getString("username"),
                    rs.getString("full_name"),
                    rs.getString("role_name"),
                    rs.getBoolean("is_active") ? "ACTIVE" : "DISABLED",
                    rs.getString("email")));
            }
        }
        return list;
    }

    public String createUser(String username, String rawPassword, String fullName, String email, int roleId) throws SQLException {
        String sql = """
            INSERT INTO user_accounts (username, password_hash, full_name, email, role_id, is_active)
            VALUES (?, ?, ?, ?, ?, TRUE)
            RETURNING user_id
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, username);
            ps.setString(2, AuthDao.sha256(rawPassword));
            ps.setString(3, fullName);
            ps.setString(4, email);
            ps.setInt(5, roleId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return "Created user (user_id = " + rs.getInt(1) + ")";
            }
        }
    }

    public String setUserActive(int userId, boolean active) throws SQLException {
        String sql = "UPDATE user_accounts SET is_active = ? WHERE user_id = ?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setBoolean(1, active);
            ps.setInt(2, userId);
            int rows = ps.executeUpdate();
            return rows == 0 ? "User not found" : "Updated user " + userId + " active=" + active;
        }
    }

    public String updateUserRole(int userId, int roleId) throws SQLException {
        String sql = "UPDATE user_accounts SET role_id = ? WHERE user_id = ?";
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, roleId);
            ps.setInt(2, userId);
            int rows = ps.executeUpdate();
            return rows == 0 ? "User not found" : "Updated user " + userId + " role_id=" + roleId;
        }
    }

    public List<AuditLog> listAuditLogs(String tableFilter, int page, int pageSize) throws SQLException {
        if (page < 1 || pageSize <= 0) {
            throw new IllegalArgumentException("Invalid page or pageSize");
        }
        boolean hasFilter = tableFilter != null && !tableFilter.isBlank();
        String sql = hasFilter
            ? """
              SELECT log_id, table_name, action, record_id, actor_user_id, detail, created_at
              FROM audit_logs
              WHERE table_name = ?
              ORDER BY log_id DESC
              LIMIT ? OFFSET ?
              """
            : """
              SELECT log_id, table_name, action, record_id, actor_user_id, detail, created_at
              FROM audit_logs
              ORDER BY log_id DESC
              LIMIT ? OFFSET ?
              """;
        List<AuditLog> list = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            int idx = 1;
            if (hasFilter) {
                ps.setString(idx++, tableFilter.trim());
            }
            ps.setInt(idx++, pageSize);
            ps.setInt(idx, (page - 1) * pageSize);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    list.add(new AuditLog(
                        rs.getInt("log_id"),
                        rs.getString("table_name"),
                        rs.getString("action"),
                        rs.getString("record_id"),
                        rs.getObject("actor_user_id", Integer.class),
                        rs.getString("detail"),
                        rs.getObject("created_at", LocalDateTime.class)
                    ));
                }
            }
        }
        return list;
    }
}
