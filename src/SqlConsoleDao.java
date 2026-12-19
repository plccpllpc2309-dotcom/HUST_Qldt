import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.ResultSetMetaData;
import java.sql.SQLException;
import java.sql.SQLWarning;
import java.sql.Statement;
import java.text.Normalizer;
import java.util.ArrayList;
import java.util.List;

public class SqlConsoleDao {
    final Connection c;

    public SqlConsoleDao(Connection c) {
        this.c = c;
    }

    public List<String> executeSql(String sql) throws SQLException {
        List<String> lines = new ArrayList<>();
        long startNs = System.nanoTime();
        try (Statement st = c.createStatement()) {
            boolean hasResult = st.execute(sql);
            collectWarnings(st.getWarnings(), lines);
            boolean sawOutput = false;
            while (true) {
                if (hasResult) {
                    sawOutput = true;
                    try (ResultSet rs = st.getResultSet()) {
                        lines.addAll(formatResultSet(rs, 200));
                    }
                } else {
                    int count = st.getUpdateCount();
                    if (count == -1) {
                        break;
                    }
                    sawOutput = true;
                    lines.add("OK (" + count + " row(s) affected)");
                }
                hasResult = st.getMoreResults();
            }
            if (!sawOutput) {
                lines.add("OK");
            }
        }
        double elapsedMs = (System.nanoTime() - startNs) / 1_000_000.0;
        lines.add(String.format("Time: %.2f ms", elapsedMs));
        return lines;
    }

    public List<String> executeScriptFile(String filePath) throws SQLException, IOException {
        Path resolved = resolveScriptPath(filePath);
        String content = Files.readString(resolved);
        List<String> statements = splitSqlStatements(content);
        List<String> output = new ArrayList<>();
        long startNs = System.nanoTime();
        int executed = 0;
        try (Statement st = c.createStatement()) {
            for (String stmt : statements) {
                boolean hasResult = st.execute(stmt);
                collectWarnings(st.getWarnings(), output);
                while (true) {
                    if (hasResult) {
                        try (ResultSet rs = st.getResultSet()) {
                            while (rs.next()) {
                            }
                        }
                    } else if (st.getUpdateCount() == -1) {
                        break;
                    }
                    hasResult = st.getMoreResults();
                }
                st.clearWarnings();
                executed++;
            }
        }
        double elapsedMs = (System.nanoTime() - startNs) / 1_000_000.0;
        output.add(String.format("Executed %d statement(s) from %s (%.2f ms)",
            executed, resolved.getFileName(), elapsedMs));
        return output;
    }

    public List<String> restoreOriginalData() throws SQLException, IOException {
        List<String> lines = new ArrayList<>(executeScriptFile("sql/04_seed_data.sql"));
        lines.addAll(executeSql("""
            SELECT 'students' AS table_name, COUNT(*) AS rows FROM students
            UNION ALL SELECT 'lecturers', COUNT(*) FROM lecturers
            UNION ALL SELECT 'courses', COUNT(*) FROM courses
            UNION ALL SELECT 'class_sections', COUNT(*) FROM class_sections
            UNION ALL SELECT 'registrations', COUNT(*) FROM registrations
            UNION ALL SELECT 'grades', COUNT(*) FROM grades
            UNION ALL SELECT 'tuitions', COUNT(*) FROM tuitions
            UNION ALL SELECT 'payments', COUNT(*) FROM payments
            """));
        return lines;
    }

    public List<String> resetDemoData() throws SQLException, IOException {
        List<String> lines = new ArrayList<>(executeScriptFile("sql/06_demo_reset.sql"));
        lines.addAll(executeSql("""
            SELECT section_id, section_code, course_id, enrolled_count, max_capacity, status
            FROM vw_open_sections
            WHERE semester_id = '20261' AND section_id BETWEEN 101 AND 106
            ORDER BY section_id
            """));
        return lines;
    }

    public List<String> listTables() throws SQLException {
        return executeSql("""
            SELECT table_name
            FROM information_schema.tables
            WHERE table_schema = 'public' AND table_type = 'BASE TABLE'
            ORDER BY table_name
            """);
    }

    public List<String> listViews() throws SQLException {
        return executeSql("""
            SELECT viewname
            FROM pg_views
            WHERE schemaname = 'public'
            ORDER BY viewname
            """);
    }

    public List<String> listRelations() throws SQLException {
        return executeSql("""
            SELECT n.nspname AS schema,
                   c.relname AS name,
                   CASE c.relkind
                       WHEN 'r' THEN 'table'
                       WHEN 'v' THEN 'view'
                       WHEN 'm' THEN 'materialized view'
                       WHEN 'S' THEN 'sequence'
                       ELSE c.relkind::text
                   END AS type,
                   pg_get_userbyid(c.relowner) AS owner
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
              AND c.relkind IN ('r', 'p', 'v', 'm', 'S')
            ORDER BY CASE c.relkind WHEN 'r' THEN 1 WHEN 'v' THEN 2 WHEN 'S' THEN 3 ELSE 4 END, c.relname
            """);
    }

    public List<String> describeRelation(String rawName) throws SQLException {
        String cleanName = sanitizeRelationName(rawName);
        if (cleanName.isEmpty()) {
            return listRelations();
        }

        int relOid = 0;
        String relKind = "";
        boolean rlsEnabled = false;
        String findSql = """
            SELECT c.oid, c.relkind::text AS relkind, c.relrowsecurity
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public' AND c.relname = ?
            """;
        try (PreparedStatement ps = c.prepareStatement(findSql)) {
            ps.setString(1, cleanName);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) {
                    return List.of("Did not find any relation named \"" + cleanName + "\" in schema public.");
                }
                relOid = rs.getInt("oid");
                relKind = rs.getString("relkind");
                rlsEnabled = rs.getBoolean("relrowsecurity");
            }
        }

        String kindLabel = switch (relKind) {
            case "r", "p" -> "Table";
            case "v" -> "View";
            case "S" -> "Sequence";
            default -> "Relation";
        };

        List<String> lines = new ArrayList<>();
        lines.add(kindLabel + " \"public." + cleanName + "\"" + (rlsEnabled ? " [Row-Level Security: ENABLED]" : ""));

        String colsSql = """
            SELECT a.attname AS column_name,
                   pg_catalog.format_type(a.atttypid, a.atttypmod) AS data_type,
                   CASE WHEN a.attnotnull THEN 'NOT NULL' ELSE 'NULL' END AS nullable,
                   COALESCE(pg_get_expr(d.adbin, d.adrelid), '') AS default_value
            FROM pg_attribute a
            LEFT JOIN pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
            WHERE a.attrelid = ? AND a.attnum > 0 AND NOT a.attisdropped
            ORDER BY a.attnum
            """;
        try (PreparedStatement ps = c.prepareStatement(colsSql)) {
            ps.setInt(1, relOid);
            try (ResultSet rs = ps.executeQuery()) {
                lines.addAll(formatResultSet(rs, 200));
            }
        }

        String idxSql = """
            SELECT i.relname AS index_name,
                   pg_get_indexdef(i.oid) AS definition
            FROM pg_index x
            JOIN pg_class i ON i.oid = x.indexrelid
            WHERE x.indrelid = ?
            ORDER BY x.indisprimary DESC, x.indisunique DESC, i.relname
            """;
        List<String> idxLines = queryFormattedLines(idxSql, relOid);
        if (!idxLines.isEmpty()) {
            lines.add("Indexes:");
            lines.addAll(idxLines);
        }

        String conSql = """
            SELECT conname AS constraint_name,
                   CASE contype
                       WHEN 'p' THEN 'PRIMARY KEY'
                       WHEN 'u' THEN 'UNIQUE'
                       WHEN 'f' THEN 'FOREIGN KEY'
                       WHEN 'c' THEN 'CHECK'
                       ELSE contype::text
                   END AS type,
                   pg_get_constraintdef(oid, true) AS definition
            FROM pg_constraint
            WHERE conrelid = ?
            ORDER BY CASE contype WHEN 'p' THEN 1 WHEN 'u' THEN 2 WHEN 'f' THEN 3 WHEN 'c' THEN 4 ELSE 5 END, conname
            """;
        List<String> conLines = queryFormattedLines(conSql, relOid);
        if (!conLines.isEmpty()) {
            lines.add("Constraints:");
            lines.addAll(conLines);
        }

        String refSql = """
            SELECT conf.relname || ' (' || con.conname || ')' AS referenced_by,
                   pg_get_constraintdef(con.oid, true) AS definition
            FROM pg_constraint con
            JOIN pg_class conf ON conf.oid = con.conrelid
            WHERE con.confrelid = ? AND con.contype = 'f'
            ORDER BY conf.relname, con.conname
            """;
        List<String> refLines = queryFormattedLines(refSql, relOid);
        if (!refLines.isEmpty()) {
            lines.add("Referenced by:");
            lines.addAll(refLines);
        }

        String trgSql = """
            SELECT tgname AS trigger_name,
                   pg_get_triggerdef(oid, true) AS definition
            FROM pg_trigger
            WHERE tgrelid = ? AND NOT tgisinternal
            ORDER BY tgname
            """;
        List<String> trgLines = queryFormattedLines(trgSql, relOid);
        if (!trgLines.isEmpty()) {
            lines.add("Triggers:");
            lines.addAll(trgLines);
        }

        String polSql = """
            SELECT policyname,
                   cmd,
                   roles::text AS roles,
                   COALESCE(qual, '') AS using_expr,
                   COALESCE(with_check, '') AS check_expr
            FROM pg_policies
            WHERE schemaname = 'public' AND tablename = ?
            ORDER BY policyname
            """;
        List<String> polLines = queryFormattedLines(polSql, cleanName);
        if (!polLines.isEmpty()) {
            lines.add("RLS Policies:");
            lines.addAll(polLines);
        }

        return lines;
    }

    public List<String> listDatabases() throws SQLException {
        return executeSql("""
            SELECT d.datname AS name,
                   pg_get_userbyid(d.datdba) AS owner,
                   pg_encoding_to_char(d.encoding) AS encoding,
                   d.datcollate AS collate,
                   CASE WHEN has_database_privilege(d.datname, 'CONNECT')
                        THEN pg_size_pretty(pg_database_size(d.datname))
                        ELSE '(no access)' END AS size
            FROM pg_database d
            WHERE NOT d.datistemplate
            ORDER BY d.datname
            """);
    }

    public List<String> listRolesInfo() throws SQLException {
        return executeSql("""
            SELECT r.rolname AS role_name,
                   r.rolsuper AS superuser,
                   r.rolcreaterole AS create_role,
                   r.rolcreatedb AS create_db,
                   r.rolcanlogin AS can_login,
                   COALESCE((
                       SELECT STRING_AGG(g.rolname, ', ' ORDER BY g.rolname)
                       FROM pg_auth_members m
                       JOIN pg_roles g ON g.oid = m.roleid
                       WHERE m.member = r.oid
                   ), '') AS member_of
            FROM pg_roles r
            WHERE r.rolname NOT LIKE 'pg_%'
            ORDER BY r.rolname
            """);
    }

    public List<String> listPrivileges(String optionalName) throws SQLException {
        String filter = sanitizeRelationName(optionalName);
        String sql = """
            SELECT c.relname AS name,
                   CASE c.relkind WHEN 'r' THEN 'table' WHEN 'v' THEN 'view' ELSE c.relkind::text END AS type,
                   c.relrowsecurity AS rls,
                   COALESCE(array_to_string(c.relacl, ' | '), '(default)') AS access_privileges,
                   COALESCE((
                       SELECT STRING_AGG(a.attname || ': ' || array_to_string(a.attacl, ', '), ' ; ' ORDER BY a.attnum)
                       FROM pg_attribute a
                       WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped AND a.attacl IS NOT NULL
                   ), '') AS column_privileges
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = 'public'
              AND c.relkind IN ('r', 'v')
              AND (? = '' OR c.relname = ?)
            ORDER BY c.relkind, c.relname
            """;
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, filter);
            ps.setString(2, filter);
            try (ResultSet rs = ps.executeQuery()) {
                return formatResultSet(rs, 200);
            }
        }
    }

    public List<String> listRoutines() throws SQLException {
        return executeSql("""
            SELECT p.proname AS name,
                   CASE p.prokind WHEN 'p' THEN 'procedure' WHEN 'f' THEN 'function' ELSE p.prokind::text END AS kind,
                   COALESCE(pg_get_function_result(p.oid), '') AS result_type,
                   pg_get_function_arguments(p.oid) AS argument_types,
                   CASE WHEN p.prosecdef THEN 'DEFINER' ELSE 'INVOKER' END AS security
            FROM pg_proc p
            JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = 'public'
              AND p.prokind IN ('f', 'p')
            ORDER BY p.prokind, p.proname
            """);
    }

    public List<String> listIndexes() throws SQLException {
        return executeSql("""
            SELECT tablename AS table_name,
                   indexname AS index_name,
                   indexdef
            FROM pg_indexes
            WHERE schemaname = 'public'
            ORDER BY tablename, indexname
            """);
    }

    public List<String> listIndividualQueries(String memberKey) throws IOException {
        Path file = resolveIndividualFile(memberKey);
        List<String> lines = Files.readAllLines(file);
        List<String> out = new ArrayList<>();
        out.add("Queries in " + file.getFileName() + ":");
        for (String line : lines) {
            if (line.startsWith("-- Câu ")) {
                out.add("  " + formatQuestionHeader(line));
            }
        }
        return out;
    }

    public List<String> runIndividualQuery(String memberKey, int questionNo) throws SQLException, IOException {
        Path file = resolveIndividualFile(memberKey);
        List<String> lines = Files.readAllLines(file);
        String prefix = "-- Câu " + questionNo + " |";
        String header = null;
        StringBuilder block = new StringBuilder();
        List<String> noteComments = new ArrayList<>();
        boolean inTarget = false;

        for (String line : lines) {
            if (line.startsWith("-- Câu ")) {
                if (inTarget) {
                    break;
                }
                if (line.startsWith(prefix)) {
                    inTarget = true;
                    header = line;
                }
            } else if (inTarget) {
                if (line.startsWith("-- =====")) {
                    break;
                }
                if (line.trim().startsWith("--")) {
                    noteComments.add(line);
                }
                block.append(line).append('\n');
            }
        }

        if (header == null) {
            return List.of("Question " + questionNo + " not found in " + file.getFileName());
        }

        List<String> output = new ArrayList<>();
        output.add(formatQuestionHeader(header));
        for (String note : noteComments) {
            output.add(toPlainAscii(note));
        }

        List<String> stmts = splitSqlStatements(block.toString());
        for (String stmt : stmts) {
            output.add("SQL> " + stmt + ";");
            output.addAll(executeSql(stmt));
        }
        return output;
    }

    private List<String> queryFormattedLines(String sql, int intParam) throws SQLException {
        List<String> lines = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setInt(1, intParam);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    int cols = rs.getMetaData().getColumnCount();
                    StringBuilder sb = new StringBuilder("  ");
                    for (int i = 1; i <= cols; i++) {
                        if (i > 1) {
                            sb.append(" | ");
                        }
                        String v = rs.getString(i);
                        sb.append(v == null ? "" : v);
                    }
                    lines.add(sb.toString());
                }
            }
        }
        return lines;
    }

    private List<String> queryFormattedLines(String sql, String strParam) throws SQLException {
        List<String> lines = new ArrayList<>();
        try (PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, strParam);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    int cols = rs.getMetaData().getColumnCount();
                    StringBuilder sb = new StringBuilder("  ");
                    for (int i = 1; i <= cols; i++) {
                        if (i > 1) {
                            sb.append(" | ");
                        }
                        String v = rs.getString(i);
                        sb.append(v == null ? "" : v);
                    }
                    lines.add(sb.toString());
                }
            }
        }
        return lines;
    }

    private static String sanitizeRelationName(String rawName) {
        if (rawName == null) {
            return "";
        }
        String s = rawName.trim();
        while (s.endsWith(";")) {
            s = s.substring(0, s.length() - 1).trim();
        }
        if (s.startsWith("\"") && s.endsWith("\"") && s.length() >= 2) {
            s = s.substring(1, s.length() - 1);
        }
        if (s.startsWith("public.")) {
            s = s.substring("public.".length());
        }
        return s.toLowerCase();
    }

    private static Path resolveIndividualFile(String memberKey) throws IOException {
        String key = memberKey == null ? "" : memberKey.trim().toLowerCase();
        String relPath = switch (key) {
            case "son", "202417193" -> "sql/individual/202417193_bui_duc_son.sql";
            case "bao", "202417101" -> "sql/individual/202417101_pham_duc_gia_bao.sql";
            case "cong", "202417102" -> "sql/individual/202417102_pham_le_cong.sql";
            default -> throw new IOException("Unknown member '" + memberKey + "'. Use: son | bao | cong");
        };
        return resolveScriptPath(relPath);
    }

    public static boolean isStatementComplete(String buffer) {
        if (buffer == null) {
            return false;
        }
        boolean inSingle = false;
        boolean inLineComment = false;
        boolean inBlockComment = false;
        String dollarTag = null;
        char lastSig = '\0';
        int n = buffer.length();
        for (int i = 0; i < n; i++) {
            char ch = buffer.charAt(i);
            char next = (i + 1 < n) ? buffer.charAt(i + 1) : '\0';
            if (inLineComment) {
                if (ch == '\n') {
                    inLineComment = false;
                }
                continue;
            }
            if (inBlockComment) {
                if (ch == '*' && next == '/') {
                    inBlockComment = false;
                    i++;
                }
                continue;
            }
            if (dollarTag != null) {
                if (ch == '$') {
                    String tag = matchDollarTag(buffer, i);
                    if (dollarTag.equals(tag)) {
                        dollarTag = null;
                        lastSig = '$';
                        i += tag.length() - 1;
                    }
                }
                continue;
            }
            if (inSingle) {
                if (ch == '\'') {
                    if (next == '\'') {
                        i++;
                    } else {
                        inSingle = false;
                        lastSig = '\'';
                    }
                }
                continue;
            }
            if (ch == '-' && next == '-') {
                inLineComment = true;
                i++;
                continue;
            }
            if (ch == '/' && next == '*') {
                inBlockComment = true;
                i++;
                continue;
            }
            if (ch == '\'') {
                inSingle = true;
                lastSig = '\'';
                continue;
            }
            if (ch == '$') {
                String tag = matchDollarTag(buffer, i);
                if (tag != null) {
                    dollarTag = tag;
                    i += tag.length() - 1;
                    continue;
                }
            }
            if (!Character.isWhitespace(ch)) {
                lastSig = ch;
            }
        }
        return !inSingle && !inBlockComment && dollarTag == null && lastSig == ';';
    }

    public static List<String> splitSqlStatements(String script) {
        List<String> statements = new ArrayList<>();
        if (script == null) {
            return statements;
        }
        StringBuilder cur = new StringBuilder();
        boolean inSingle = false;
        boolean inLineComment = false;
        boolean inBlockComment = false;
        String dollarTag = null;
        int n = script.length();
        for (int i = 0; i < n; i++) {
            char ch = script.charAt(i);
            char next = (i + 1 < n) ? script.charAt(i + 1) : '\0';
            if (inLineComment) {
                if (ch == '\n') {
                    inLineComment = false;
                    cur.append('\n');
                }
                continue;
            }
            if (inBlockComment) {
                if (ch == '*' && next == '/') {
                    inBlockComment = false;
                    i++;
                }
                continue;
            }
            if (dollarTag != null) {
                if (ch == '$') {
                    String tag = matchDollarTag(script, i);
                    if (dollarTag.equals(tag)) {
                        cur.append(tag);
                        dollarTag = null;
                        i += tag.length() - 1;
                        continue;
                    }
                }
                cur.append(ch);
                continue;
            }
            if (inSingle) {
                cur.append(ch);
                if (ch == '\'') {
                    if (next == '\'') {
                        cur.append(next);
                        i++;
                    } else {
                        inSingle = false;
                    }
                }
                continue;
            }
            if (ch == '-' && next == '-') {
                inLineComment = true;
                i++;
                continue;
            }
            if (ch == '/' && next == '*') {
                inBlockComment = true;
                i++;
                continue;
            }
            if (ch == '\'') {
                inSingle = true;
                cur.append(ch);
                continue;
            }
            if (ch == '$') {
                String tag = matchDollarTag(script, i);
                if (tag != null) {
                    dollarTag = tag;
                    cur.append(tag);
                    i += tag.length() - 1;
                    continue;
                }
            }
            if (ch == ';') {
                String trimmed = cur.toString().trim();
                if (!trimmed.isEmpty()) {
                    statements.add(trimmed);
                }
                cur.setLength(0);
                continue;
            }
            cur.append(ch);
        }
        String tail = cur.toString().trim();
        if (!tail.isEmpty()) {
            statements.add(tail);
        }
        return statements;
    }

    private static String matchDollarTag(String s, int start) {
        if (s.charAt(start) != '$') {
            return null;
        }
        int end = start + 1;
        while (end < s.length()) {
            char c = s.charAt(end);
            if (c == '$') {
                return s.substring(start, end + 1);
            }
            if (!(Character.isLetterOrDigit(c) || c == '_')) {
                return null;
            }
            end++;
        }
        return null;
    }

    private static Path resolveScriptPath(String filePath) throws IOException {
        Path p = Path.of(filePath);
        if (Files.isRegularFile(p)) {
            return p;
        }
        Path alt = Path.of("academic-mgmt", filePath);
        if (Files.isRegularFile(alt)) {
            return alt;
        }
        throw new IOException("Script file not found: " + filePath);
    }

    private static String formatQuestionHeader(String rawHeader) {
        String plain = toPlainAscii(rawHeader == null ? "" : rawHeader.trim());
        if (plain.startsWith("-- ")) {
            plain = plain.substring(3).trim();
        }
        int firstPipe = plain.indexOf('|');
        int reqIdx = plain.indexOf("Yeu cau:");
        if (firstPipe > 0 && reqIdx > firstPipe) {
            String title = plain.substring(0, firstPipe).trim();
            String desc = plain.substring(reqIdx + "Yeu cau:".length()).trim();
            return title + " : " + desc;
        }
        return plain;
    }

    private static String toPlainAscii(String text) {
        if (text == null) {
            return "";
        }
        String replaced = text
            .replace('Đ', 'D')
            .replace('đ', 'd')
            .replace('—', '-')
            .replace('–', '-')
            .replace("→", "->")
            .replace('‘', '\'')
            .replace('’', '\'')
            .replace('“', '"')
            .replace('”', '"');
        String normalized = Normalizer.normalize(replaced, Normalizer.Form.NFD);
        return normalized.replaceAll("\\p{InCombiningDiacriticalMarks}+", "");
    }

    private static void collectWarnings(SQLWarning w, List<String> lines) {
        while (w != null) {
            String msg = w.getMessage();
            if (msg != null && !msg.isBlank()) {
                lines.add("NOTICE: " + toPlainAscii(msg.trim()));
            }
            w = w.getNextWarning();
        }
    }

    private static List<String> formatResultSet(ResultSet rs, int maxRows) throws SQLException {
        ResultSetMetaData md = rs.getMetaData();
        int cols = md.getColumnCount();
        String[] headers = new String[cols];
        int[] widths = new int[cols];
        for (int i = 0; i < cols; i++) {
            String label = md.getColumnLabel(i + 1);
            headers[i] = label == null ? "" : label;
            widths[i] = headers[i].length();
        }

        List<String[]> rows = new ArrayList<>();
        boolean truncated = false;
        while (rs.next()) {
            if (rows.size() >= maxRows) {
                truncated = true;
                break;
            }
            String[] row = new String[cols];
            for (int i = 0; i < cols; i++) {
                String val = rs.getString(i + 1);
                if (val == null) {
                    val = "NULL";
                } else {
                    val = toPlainAscii(val.replace('\n', ' ').replace('\r', ' '));
                    if (val.length() > 110) {
                        val = val.substring(0, 107) + "...";
                    }
                }
                row[i] = val;
                if (val.length() > widths[i]) {
                    widths[i] = val.length();
                }
            }
            rows.add(row);
        }

        List<String> out = new ArrayList<>();
        StringBuilder hdr = new StringBuilder(" ");
        StringBuilder sep = new StringBuilder();
        for (int i = 0; i < cols; i++) {
            if (i > 0) {
                hdr.append(" | ");
                sep.append("-+-");
            }
            hdr.append(String.format("%-" + widths[i] + "s", headers[i]));
            sep.append("-".repeat(widths[i] + (i == 0 || i == cols - 1 ? 1 : 0)));
        }
        out.add(hdr.toString());
        out.add(sep.toString());
        for (String[] r : rows) {
            StringBuilder line = new StringBuilder(" ");
            for (int i = 0; i < cols; i++) {
                if (i > 0) {
                    line.append(" | ");
                }
                line.append(String.format("%-" + widths[i] + "s", r[i]));
            }
            out.add(line.toString());
        }
        if (truncated) {
            out.add("... (truncated at " + maxRows + " rows)");
        }
        out.add("(" + rows.size() + (rows.size() == 1 ? " row)" : " rows)"));
        return out;
    }
}
