import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public class Db {
    static {
        if ("Asia/Saigon".equals(java.util.TimeZone.getDefault().getID())) {
            java.util.TimeZone.setDefault(java.util.TimeZone.getTimeZone("Asia/Ho_Chi_Minh"));
        }
    }

    private static final String URL = envOrDefault("DB_URL", "jdbc:postgresql://localhost:5432/academic_mgmt");
    private static final String USER = envOrDefault("DB_USER", "app_user");
    private static final String PASS = envOrDefault("DB_PASS", "app123");

    private static String envOrDefault(String key, String fallback) {
        String val = System.getenv(key);
        return (val == null || val.isBlank()) ? fallback : val;
    }

    public static Connection connect() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASS);
    }

    public static Connection connectAs(String user, String pass) throws SQLException {
        return DriverManager.getConnection(URL, user, pass);
    }

    public static Connection connectForRole(String roleName) throws SQLException {
        return switch (roleName) {
            case "STUDENT" -> connectAs(
                envOrDefault("DB_STUDENT_USER", "db_student"),
                envOrDefault("DB_STUDENT_PASS", "stu123"));
            case "LECTURER" -> connectAs(
                envOrDefault("DB_LECTURER_USER", "db_lecturer"),
                envOrDefault("DB_LECTURER_PASS", "lec123"));
            case "ACADEMIC_AFFAIRS" -> connectAs(
                envOrDefault("DB_ACADEMIC_USER", "db_academic"),
                envOrDefault("DB_ACADEMIC_PASS", "acad123"));
            case "FACULTY_STAFF" -> connectAs(
                envOrDefault("DB_FACULTY_USER", "db_faculty"),
                envOrDefault("DB_FACULTY_PASS", "fac123"));
            case "FINANCE" -> connectAs(
                envOrDefault("DB_FINANCE_USER", "db_finance"),
                envOrDefault("DB_FINANCE_PASS", "fin123"));
            case "ADMIN" -> connectAs(
                envOrDefault("DB_ADMIN_ROLE_USER", "db_admin"),
                envOrDefault("DB_ADMIN_ROLE_PASS", "adm123"));
            default -> throw new SQLException("Unsupported application role: " + roleName);
        };
    }

    public static String defaultAdminUser() {
        return envOrDefault("DB_ADMIN_USER", "postgres");
    }
}
