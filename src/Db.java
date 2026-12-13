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
}
