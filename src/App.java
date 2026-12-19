import java.io.Console;
import java.io.IOException;
import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeParseException;
import java.util.List;
import java.util.Scanner;

public class App {
    private static final Scanner in = new Scanner(System.in);

    public static void main(String[] args) {
        try (Connection c = Db.connect()) {
            System.out.println("Connected as gateway " + c.getMetaData().getUserName());
            AuthDao authDao = new AuthDao(c);
            DemoDao demoDao = new DemoDao(c);

            while (true) {
                System.out.println("\n===== HUST ACADEMIC MANAGEMENT SYSTEM (QLDT) =====");
                System.out.println("1. Login by role (switches to per-role PostgreSQL account + RLS)");
                System.out.println("2. Presentation showcase queries (run >= 3 queries on Terminal)");
                System.out.println("3. Interactive SQL console (psql-style + Restore original data)");
                System.out.println("0. Exit");
                int mainChoice = readInt("Choose: ");
                if (mainChoice == 0) {
                    System.out.println("Bye");
                    return;
                }
                if (mainChoice == 2) {
                    showcaseMenu(demoDao);
                    continue;
                }
                if (mainChoice == 3) {
                    sqlConsoleMenu(c);
                    continue;
                }
                if (mainChoice != 1) {
                    System.out.println("Invalid choice");
                    continue;
                }
                String username = readLine("Username: ");
                String password = readPassword("Password: ");
                UserSession session = authDao.login(username, password);
                if (session == null) {
                    System.out.println("Invalid credentials or inactive account");
                    continue;
                }
                try (Connection roleConn = Db.connectForRole(session.roleName())) {
                    AuthDao.bindRoleContext(roleConn, session);
                    System.out.println("Logged in: " + session + " [DB role: " + roleConn.getMetaData().getUserName() + "]");
                    switch (session.roleName()) {
                        case "STUDENT" -> studentMenu(
                            session,
                            new RegistrationDao(roleConn),
                            new GradeDao(roleConn),
                            new FinanceDao(roleConn));
                        case "LECTURER" -> lecturerMenu(session, new GradeDao(roleConn));
                        case "ACADEMIC_AFFAIRS", "FACULTY_STAFF" -> academicMenu(
                            session,
                            new AcademicDao(roleConn),
                            new GradeDao(roleConn));
                        case "FINANCE" -> financeMenu(
                            session,
                            new AcademicDao(roleConn),
                            new FinanceDao(roleConn));
                        case "ADMIN" -> adminMenu(session, new AdminDao(roleConn));
                        default -> System.out.println("Unsupported role: " + session.roleName());
                    }
                }
            }
        } catch (SQLException e) {
            System.out.println("Cannot connect: " + e.getMessage());
        }
    }

    private static void showcaseMenu(DemoDao demoDao) {
        while (true) {
            System.out.println("\n===== PRESENTATION SHOWCASE QUERIES =====");
            System.out.println("1. Database scale summary (>= 1,000 rows check)");
            System.out.println("2. Open class sections overview (semester 20261)");
            System.out.println("3. Top 10 students by CPA");
            System.out.println("4. Course grade distribution (semester 20241)");
            System.out.println("5. Tuition & collection summary by program (semester 20251)");
            System.out.println("6. Run all 5 showcase queries");
            System.out.println("0. Back");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> printLines(demoDao.databaseScaleSummary());
                    case 2 -> printLines(demoDao.topOpenSections(readLine("semester_id (e.g. 20261): ")));
                    case 3 -> printLines(demoDao.topStudentsByCpa(10));
                    case 4 -> printLines(demoDao.courseGradeDistribution(readLine("semester_id (e.g. 20241): ")));
                    case 5 -> printLines(demoDao.semesterTuitionOverview(readLine("semester_id (e.g. 20251): ")));
                    case 6 -> {
                        System.out.println("\n--- Query 1: Database Scale Summary ---");
                        printLines(demoDao.databaseScaleSummary());
                        System.out.println("\n--- Query 2: Open Class Sections (20261) ---");
                        printLines(demoDao.topOpenSections("20261"));
                        System.out.println("\n--- Query 3: Top 10 Students by CPA ---");
                        printLines(demoDao.topStudentsByCpa(10));
                        System.out.println("\n--- Query 4: Course Grade Distribution (20241) ---");
                        printLines(demoDao.courseGradeDistribution("20241"));
                        System.out.println("\n--- Query 5: Tuition Summary by Program (20251) ---");
                        printLines(demoDao.semesterTuitionOverview("20251"));
                    }
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void sqlConsoleMenu(Connection appConn) {
        while (true) {
            System.out.println("\n===== SQL CONSOLE CONNECTION =====");
            System.out.println("1. Connect as postgres / custom DB user (full SQL, DDL/DML, \\run, \\restore)");
            System.out.println("2. Use current app_user gateway (least-privilege mode: blocks students/user_accounts)");
            System.out.println("3. Connect as a per-role DB account (db_student/db_lecturer/... + RLS test)");
            System.out.println("0. Back");
            int choice = readInt("Choose: ");
            if (choice == 0) {
                return;
            }
            if (choice == 2) {
                runSqlRepl(appConn);
                continue;
            }
            if (choice == 3) {
                connectRoleConsole();
                continue;
            }
            if (choice != 1) {
                System.out.println("Invalid choice");
                continue;
            }
            String defaultAdmin = Db.defaultAdminUser();
            String dbUser = readLine("DB username [" + defaultAdmin + "]: ");
            if (dbUser.isEmpty()) {
                dbUser = defaultAdmin;
            }
            String dbPass = readPassword("DB password: ");
            if (dbPass.isEmpty()) {
                String envPass = System.getenv("DB_ADMIN_PASS");
                if (envPass != null) {
                    dbPass = envPass;
                }
            }
            try (Connection adminConn = Db.connectAs(dbUser, dbPass)) {
                runSqlRepl(adminConn);
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void connectRoleConsole() {
        System.out.println("Roles: 1=STUDENT (db_student) | 2=LECTURER (db_lecturer) | 3=ACADEMIC_AFFAIRS (db_academic)");
        System.out.println("       4=FACULTY_STAFF (db_faculty) | 5=FINANCE (db_finance) | 6=ADMIN (db_admin)");
        int rChoice = readInt("Role (1-6): ");
        String roleName = switch (rChoice) {
            case 1 -> "STUDENT";
            case 2 -> "LECTURER";
            case 3 -> "ACADEMIC_AFFAIRS";
            case 4 -> "FACULTY_STAFF";
            case 5 -> "FINANCE";
            case 6 -> "ADMIN";
            default -> "";
        };
        if (roleName.isEmpty()) {
            System.out.println("Invalid role");
            return;
        }
        try (Connection roleConn = Db.connectForRole(roleName)) {
            if ("STUDENT".equals(roleName)) {
                String sid = readLine("Bind app.current_student_id (e.g. 202417193, empty=none): ");
                AuthDao.bindConsoleContext(roleConn, sid, "");
            } else if ("LECTURER".equals(roleName)) {
                String lid = readLine("Bind app.current_lecturer_id (e.g. GV001, empty=none): ");
                AuthDao.bindConsoleContext(roleConn, "", lid);
            }
            runSqlRepl(roleConn);
        } catch (SQLException e) {
            printSqlError(e);
        }
    }

    private static void runSqlRepl(Connection conn) {
        SqlConsoleDao dao = new SqlConsoleDao(conn);
        String userName = "";
        try {
            userName = conn.getMetaData().getUserName();
        } catch (SQLException e) {
            printSqlError(e);
        }
        System.out.println("\nConnected to Interactive SQL Console as: " + userName);
        printConsoleHelp();
        StringBuilder buffer = new StringBuilder();
        while (true) {
            System.out.print(buffer.isEmpty() ? userName + "@academic_mgmt=> " : userName + "@academic_mgmt-> ");
            if (!in.hasNextLine()) {
                return;
            }
            String rawLine = in.nextLine();
            String trimmed = rawLine.trim();
            if (buffer.isEmpty()) {
                if (trimmed.isEmpty()) {
                    continue;
                }
                if (trimmed.equals("\\q")) {
                    return;
                }
                if (trimmed.equals("\\h") || trimmed.equals("\\?")) {
                    printConsoleHelp();
                    continue;
                }
                if (trimmed.equals("\\c")) {
                    buffer.setLength(0);
                    continue;
                }
                try {
                    if (trimmed.equals("\\d")) {
                        dao.listRelations().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.startsWith("\\d ") || trimmed.startsWith("\\d+ ")) {
                        int sp = trimmed.indexOf(' ');
                        dao.describeRelation(trimmed.substring(sp + 1)).forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\dt")) {
                        dao.listTables().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\dv")) {
                        dao.listViews().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\di")) {
                        dao.listIndexes().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\df")) {
                        dao.listRoutines().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\du")) {
                        dao.listRolesInfo().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\l")) {
                        dao.listDatabases().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\dp")) {
                        dao.listPrivileges("").forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.startsWith("\\dp ")) {
                        dao.listPrivileges(trimmed.substring(4)).forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.startsWith("\\run ")) {
                        handleRunCommand(dao, trimmed.substring(5).trim());
                        continue;
                    }
                    if (trimmed.equals("\\reset")) {
                        dao.resetDemoData().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.equals("\\restore")) {
                        dao.restoreOriginalData().forEach(System.out::println);
                        continue;
                    }
                    if (trimmed.startsWith("\\f ")) {
                        String filePath = trimmed.substring(3).trim();
                        dao.executeScriptFile(filePath).forEach(System.out::println);
                        continue;
                    }
                } catch (SQLException e) {
                    printSqlError(e);
                    continue;
                } catch (IOException e) {
                    System.out.println("File error: " + e.getMessage());
                    continue;
                }
            } else if (trimmed.equals("\\c")) {
                buffer.setLength(0);
                System.out.println("Buffer cleared.");
                continue;
            } else if (trimmed.equals("\\q")) {
                return;
            }

            if (!buffer.isEmpty()) {
                buffer.append('\n');
            }
            buffer.append(rawLine);

            if (SqlConsoleDao.isStatementComplete(buffer.toString())) {
                String script = buffer.toString();
                buffer.setLength(0);
                try {
                    for (String stmt : SqlConsoleDao.splitSqlStatements(script)) {
                        dao.executeSql(stmt).forEach(System.out::println);
                    }
                } catch (SQLException e) {
                    printSqlError(e);
                }
            }
        }
    }

    private static void handleRunCommand(SqlConsoleDao dao, String arg) throws SQLException, IOException {
        String[] parts = arg.split("\\s+");
        if (parts.length == 1 && !parts[0].isEmpty()) {
            dao.listIndividualQueries(parts[0]).forEach(System.out::println);
            return;
        }
        if (parts.length == 2) {
            try {
                int qNo = Integer.parseInt(parts[1]);
                dao.runIndividualQuery(parts[0], qNo).forEach(System.out::println);
                return;
            } catch (NumberFormatException e) {
                System.out.println("Question number must be an integer 1..20");
                return;
            }
        }
        System.out.println("Usage: \\run <son|bao|cong> [1..20]");
    }

    private static void printConsoleHelp() {
        System.out.println("Commands:");
        System.out.println("  <SQL>;                 Execute any SQL ending with ';' (supports multi-line & $$ blocks)");
        System.out.println("  \\d [name]              List all relations or inspect table/view columns, keys, triggers & RLS");
        System.out.println("  \\dt | \\dv | \\di | \\df  List tables, views, indexes, or functions/procedures");
        System.out.println("  \\l  | \\du | \\dp [tbl]  List databases, roles, or table/column ACLs & RLS status");
        System.out.println("  \\run <son|bao|cong> [N] List or run individual Q1..Q20 from sql/individual/");
        System.out.println("  \\reset | \\restore      Reset demo state (06_demo_reset) or restore all seed data (04_seed_data)");
        System.out.println("  \\f <path>              Execute a .sql script file");
        System.out.println("  \\c | \\h | \\q           Clear buffer | Help | Quit console");
    }

    private static void studentMenu(UserSession session, RegistrationDao regDao, GradeDao gradeDao, FinanceDao financeDao) {
        String sid = session.studentId();
        while (true) {
            System.out.println("\n===== STUDENT MENU (" + sid + ") =====");
            System.out.println("1. View my profile");
            System.out.println("2. View my curriculum");
            System.out.println("3. Search open class sections");
            System.out.println("4. Browse open class sections (paged)");
            System.out.println("5. Register for a class section");
            System.out.println("6. Drop a registered class");
            System.out.println("7. View my timetable");
            System.out.println("8. View my grades and GPA/CPA");
            System.out.println("9. View my tuition and payments");
            System.out.println("0. Logout");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> System.out.println(regDao.getStudentProfile(sid));
                    case 2 -> printLines(regDao.getStudentCurriculum(sid));
                    case 3 -> {
                        String sem = readLine("semester_id (e.g. 20261): ");
                        String kw = readLine("Keyword: ");
                        printSections(regDao.searchOpenSections(sem, kw));
                    }
                    case 4 -> browseOpenSections(regDao, readLine("semester_id (e.g. 20261): "));
                    case 5 -> {
                        int sectionId = readInt("section_id: ");
                        boolean pause = readLine("Pause before INSERT? (y/n): ").equalsIgnoreCase("y");
                        System.out.println(regDao.registerClass(sid, sectionId, pause));
                    }
                    case 6 -> System.out.println(regDao.dropClass(sid, readInt("registration_id: ")));
                    case 7 -> printLines(regDao.getStudentTimetable(sid, readLine("semester_id (e.g. 20261): ")));
                    case 8 -> {
                        String sem = readLine("semester_id (e.g. 20251): ");
                        if (gradeDao.hasUnpaidTuition(sid, sem)) {
                            System.out.println("Blocked: unpaid tuition debt in semester " + sem + ". Pay tuition to view grades.");
                        } else {
                            printGrades(gradeDao.getStudentGrades(sid, sem));
                            System.out.println(gradeDao.getStudentGpaAndCpa(sid, sem));
                        }
                    }
                    case 9 -> {
                        System.out.println("--- Tuition Invoices ---");
                        printTuitions(financeDao.getStudentTuitions(sid));
                        System.out.println("--- Payment Receipts ---");
                        printLines(financeDao.getStudentPayments(sid));
                    }
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void lecturerMenu(UserSession session, GradeDao gradeDao) {
        String lid = session.lecturerId();
        while (true) {
            System.out.println("\n===== LECTURER MENU (" + lid + ") =====");
            System.out.println("1. View my teaching schedule");
            System.out.println("2. View class section roster and grades");
            System.out.println("3. Enter or edit student grade");
            System.out.println("4. Submit section grades for approval");
            System.out.println("0. Logout");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> printLines(gradeDao.getLecturerSchedule(lid, readLine("semester_id (e.g. 20261): ")));
                    case 2 -> printGrades(gradeDao.getSectionRoster(lid, readInt("section_id: ")));
                    case 3 -> {
                        int gradeId = readInt("grade_id: ");
                        BigDecimal mid = readDecimal("midterm_score (0-10): ");
                        BigDecimal fin = readDecimal("final_score (0-10): ");
                        System.out.println(gradeDao.enterGrade(lid, gradeId, mid, fin));
                    }
                    case 4 -> System.out.println(gradeDao.submitSectionGrades(lid, readInt("section_id: ")));
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void academicMenu(UserSession session, AcademicDao academicDao, GradeDao gradeDao) {
        boolean isAcademicAffairs = "ACADEMIC_AFFAIRS".equals(session.roleName());
        while (true) {
            System.out.println("\n===== " + session.roleName() + " MENU =====");
            System.out.println("1. Search courses");
            System.out.println("2. Create course");
            System.out.println("3. Manage course prerequisites");
            System.out.println("4. List semesters");
            System.out.println("5. Create semester (Academic Affairs)");
            System.out.println("6. Update registration window (Academic Affairs)");
            System.out.println("7. Open class section");
            System.out.println("8. Update lecturer/room or add schedule slot");
            System.out.println("9. Browse all class sections (paged & sorted)");
            System.out.println("10. Cancel under-enrolled sections (Academic Affairs)");
            System.out.println("11. Roster / approve & lock grades / unlock grade (Academic Affairs)");
            System.out.println("12. Evaluate academic warnings (Academic Affairs)");
            System.out.println("13. Grade distribution report");
            System.out.println("0. Logout");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> {
                        List<Course> courses = academicDao.searchCourses(readLine("Keyword (empty = all): "));
                        courses.forEach(System.out::println);
                        System.out.println(courses.size() + " course(s)");
                    }
                    case 2 -> {
                        String cid = readLine("course_id: ");
                        String cname = readLine("course_name: ");
                        int fid = readInt("faculty_id: ");
                        int cr = readInt("credits: ");
                        BigDecimal mw = readDecimal("midterm_weight (e.g. 0.40): ");
                        BigDecimal fw = readDecimal("final_weight (e.g. 0.60): ");
                        System.out.println(academicDao.createCourse(cid, cname, fid, cr, mw, fw));
                    }
                    case 3 -> {
                        String sub = readLine("[a]dd or [l]ist prerequisites: ");
                        String cid = readLine("course_id: ");
                        if (sub.equalsIgnoreCase("a")) {
                            System.out.println(academicDao.addPrerequisite(cid, readLine("prereq_course_id: ")));
                        } else {
                            printLines(academicDao.listPrerequisites(cid));
                        }
                    }
                    case 4 -> printLines(academicDao.listSemesters());
                    case 5 -> {
                        if (!isAcademicAffairs) {
                            System.out.println("Unauthorized: Academic Affairs only");
                            break;
                        }
                        String sid = readLine("semester_id (e.g. 20262): ");
                        String name = readLine("semester_name: ");
                        LocalDate sd = readDate("start_date (YYYY-MM-DD): ");
                        LocalDate ed = readDate("end_date (YYYY-MM-DD): ");
                        LocalDateTime rs = readDateTime("reg_start (YYYY-MM-DDTHH:MM): ");
                        LocalDateTime re = readDateTime("reg_end (YYYY-MM-DDTHH:MM): ");
                        long rate = readLong("tuition_per_credit (VND): ");
                        boolean cur = readLine("Set as current? (y/n): ").equalsIgnoreCase("y");
                        System.out.println(academicDao.createSemester(sid, name, sd, ed, rs, re, rate, cur));
                    }
                    case 6 -> {
                        if (!isAcademicAffairs) {
                            System.out.println("Unauthorized: Academic Affairs only");
                            break;
                        }
                        String sid = readLine("semester_id: ");
                        LocalDateTime rs = readDateTime("reg_start (YYYY-MM-DDTHH:MM): ");
                        LocalDateTime re = readDateTime("reg_end (YYYY-MM-DDTHH:MM): ");
                        System.out.println(academicDao.updateRegistrationWindow(sid, rs, re));
                    }
                    case 7 -> {
                        String code = readLine("section_code: ");
                        String cid = readLine("course_id: ");
                        String sem = readLine("semester_id: ");
                        String lid = readLine("lecturer_id (optional): ");
                        String rid = readLine("room_id (optional): ");
                        int maxCap = readInt("max_capacity: ");
                        int minCap = readInt("min_capacity: ");
                        System.out.println(academicDao.openClassSection(code, cid, sem, lid, rid, maxCap, minCap));
                    }
                    case 8 -> {
                        String sub = readLine("[u]pdate lecturer/room or [s]chedule slot: ");
                        int secId = readInt("section_id: ");
                        if (sub.equalsIgnoreCase("u")) {
                            String lid = readLine("lecturer_id: ");
                            String rid = readLine("room_id: ");
                            System.out.println(academicDao.updateSectionAssignment(secId, lid, rid));
                        } else {
                            int dow = readInt("day_of_week (1=Mon..7=Sun): ");
                            int sp = readInt("start_period (1-12): ");
                            int ep = readInt("end_period (1-12): ");
                            System.out.println(academicDao.assignSectionSchedule(secId, dow, sp, ep));
                        }
                    }
                    case 9 -> {
                        String sem = readLine("semester_id (e.g. 20261): ");
                        String sort = readLine("sortBy (section_id/course_id/section_code/status): ");
                        browseAllSections(academicDao, sem, sort);
                    }
                    case 10 -> {
                        if (!isAcademicAffairs) {
                            System.out.println("Unauthorized: Academic Affairs only");
                            break;
                        }
                        List<String> res = academicDao.cancelUnderEnrolledSections(readLine("semester_id: "));
                        if (res.isEmpty()) {
                            System.out.println("No under-enrolled sections found");
                        } else {
                            printLines(res);
                        }
                    }
                    case 11 -> {
                        if (!isAcademicAffairs) {
                            System.out.println("Unauthorized: Academic Affairs only");
                            break;
                        }
                        String sub = readLine("[r]oster, [l]ock section, or [u]nlock grade: ");
                        if (sub.equalsIgnoreCase("r")) {
                            printGrades(gradeDao.getSectionRoster(null, readInt("section_id: ")));
                        } else if (sub.equalsIgnoreCase("l")) {
                            System.out.println(gradeDao.approveAndLockGrades(readInt("section_id: "), session.userId()));
                        } else if (sub.equalsIgnoreCase("u")) {
                            System.out.println(gradeDao.unlockGradeAuthorized(readInt("grade_id: ")));
                        }
                    }
                    case 12 -> {
                        if (!isAcademicAffairs) {
                            System.out.println("Unauthorized: Academic Affairs only");
                            break;
                        }
                        printLines(gradeDao.evaluateAcademicWarnings(readLine("semester_id (e.g. 20251): ")));
                    }
                    case 13 -> printLines(gradeDao.getGradeDistribution(readLine("semester_id (e.g. 20251): ")));
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void financeMenu(UserSession session, AcademicDao academicDao, FinanceDao financeDao) {
        while (true) {
            System.out.println("\n===== FINANCE MENU =====");
            System.out.println("1. List semesters and tuition rates");
            System.out.println("2. Configure semester tuition rate");
            System.out.println("3. Recalculate tuition for semester");
            System.out.println("4. View tuition list / unpaid debts");
            System.out.println("5. Record student payment");
            System.out.println("6. Finance summary report");
            System.out.println("0. Logout");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> printLines(academicDao.listSemesters());
                    case 2 -> {
                        String sem = readLine("semester_id: ");
                        long rate = readLong("new tuition_per_credit (VND): ");
                        System.out.println(financeDao.updateTuitionRate(sem, rate));
                    }
                    case 3 -> System.out.println(financeDao.recalculateSemesterTuition(readLine("semester_id: ")));
                    case 4 -> {
                        String sem = readLine("semester_id: ");
                        boolean unpaidOnly = readLine("Unpaid debt only? (y/n): ").equalsIgnoreCase("y");
                        printTuitions(financeDao.listTuitionDebts(sem, unpaidOnly));
                    }
                    case 5 -> {
                        int tid = readInt("tuition_id: ");
                        long amt = readLong("amount (VND): ");
                        String method = readLine("method (CASH/BANK_TRANSFER/ONLINE): ").toUpperCase();
                        String note = readLine("note: ");
                        System.out.println(financeDao.recordPayment(tid, amt, method, session.userId(), note));
                    }
                    case 6 -> System.out.println(financeDao.getFinanceReport(readLine("semester_id: ")));
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void adminMenu(UserSession session, AdminDao adminDao) {
        while (true) {
            System.out.println("\n===== ADMIN MENU (" + session.username() + ") =====");
            System.out.println("1. List roles");
            System.out.println("2. List user accounts");
            System.out.println("3. Create user account");
            System.out.println("4. Activate / deactivate user account");
            System.out.println("5. Change user role");
            System.out.println("6. View audit logs (paged)");
            System.out.println("0. Logout");
            int choice = readInt("Choose: ");
            try {
                switch (choice) {
                    case 1 -> printLines(adminDao.listRoles());
                    case 2 -> printLines(adminDao.listUsers());
                    case 3 -> {
                        String uname = readLine("username: ");
                        String pass = readPassword("password: ");
                        String fname = readLine("full_name: ");
                        String email = readLine("email: ");
                        int rid = readInt("role_id: ");
                        System.out.println(adminDao.createUser(uname, pass, fname, email, rid));
                    }
                    case 4 -> {
                        int uid = readInt("user_id: ");
                        boolean active = readLine("Set active? (y/n): ").equalsIgnoreCase("y");
                        System.out.println(adminDao.setUserActive(uid, active));
                    }
                    case 5 -> {
                        int uid = readInt("user_id: ");
                        int rid = readInt("new role_id: ");
                        System.out.println(adminDao.updateUserRole(uid, rid));
                    }
                    case 6 -> browseAuditLogs(adminDao, readLine("Filter table_name (empty = all): "));
                    case 0 -> { return; }
                    default -> System.out.println("Invalid choice");
                }
            } catch (SQLException e) {
                printSqlError(e);
            }
        }
    }

    private static void browseOpenSections(RegistrationDao dao, String semesterId) throws SQLException {
        int page = 1;
        while (true) {
            List<ClassSection> list = dao.listOpenSections(semesterId, page, 5);
            System.out.println("--- Open Sections Page " + page + " ---");
            printSections(list);
            String cmd = readLine("[n]ext  [p]rev  [b]ack: ");
            if (cmd.equals("n") && !list.isEmpty()) page++;
            else if (cmd.equals("p") && page > 1) page--;
            else if (cmd.equals("b")) return;
        }
    }

    private static void browseAllSections(AcademicDao dao, String semesterId, String sortBy) throws SQLException {
        int page = 1;
        while (true) {
            List<ClassSection> list = dao.listAllSections(semesterId, sortBy, page, 5);
            System.out.println("--- All Sections Page " + page + " ---");
            printSections(list);
            String cmd = readLine("[n]ext  [p]rev  [b]ack: ");
            if (cmd.equals("n") && !list.isEmpty()) page++;
            else if (cmd.equals("p") && page > 1) page--;
            else if (cmd.equals("b")) return;
        }
    }

    private static void browseAuditLogs(AdminDao dao, String tableFilter) throws SQLException {
        int page = 1;
        while (true) {
            List<AuditLog> logs = dao.listAuditLogs(tableFilter, page, 10);
            System.out.println("--- Audit Logs Page " + page + " ---");
            logs.forEach(System.out::println);
            System.out.println(logs.size() + " log(s)");
            String cmd = readLine("[n]ext  [p]rev  [b]ack: ");
            if (cmd.equals("n") && !logs.isEmpty()) page++;
            else if (cmd.equals("p") && page > 1) page--;
            else if (cmd.equals("b")) return;
        }
    }

    static void pause(String message) {
        readLine(message + " Press Enter to continue...");
    }

    private static void printSqlError(SQLException e) {
        System.out.println("SQLState " + e.getSQLState() + ": " + e.getMessage());
    }

    private static void printSections(List<ClassSection> list) {
        list.forEach(System.out::println);
        System.out.println(list.size() + " section(s)");
    }

    private static void printGrades(List<GradeRecord> list) {
        list.forEach(System.out::println);
        System.out.println(list.size() + " grade(s)");
    }

    private static void printTuitions(List<TuitionSummary> list) {
        list.forEach(System.out::println);
        System.out.println(list.size() + " invoice(s)");
    }

    private static void printLines(List<String> lines) {
        lines.forEach(System.out::println);
        System.out.println(lines.size() + " row(s)");
    }

    private static String readLine(String prompt) {
        System.out.print(prompt);
        return in.nextLine().trim();
    }

    private static String readPassword(String prompt) {
        Console console = System.console();
        if (console == null) {
            return readLine(prompt);
        }
        char[] chars = console.readPassword("%s", prompt);
        return chars == null ? "" : new String(chars).trim();
    }

    private static int readInt(String prompt) {
        while (true) {
            try {
                return Integer.parseInt(readLine(prompt));
            } catch (NumberFormatException e) {
                System.out.println("Please enter an integer");
            }
        }
    }

    private static long readLong(String prompt) {
        while (true) {
            try {
                return Long.parseLong(readLine(prompt));
            } catch (NumberFormatException e) {
                System.out.println("Please enter a whole number");
            }
        }
    }

    private static BigDecimal readDecimal(String prompt) {
        while (true) {
            try {
                return new BigDecimal(readLine(prompt));
            } catch (NumberFormatException e) {
                System.out.println("Please enter a decimal number");
            }
        }
    }

    private static LocalDate readDate(String prompt) {
        while (true) {
            try {
                return LocalDate.parse(readLine(prompt));
            } catch (DateTimeParseException e) {
                System.out.println("Use format YYYY-MM-DD");
            }
        }
    }

    private static LocalDateTime readDateTime(String prompt) {
        while (true) {
            try {
                return LocalDateTime.parse(readLine(prompt));
            } catch (DateTimeParseException e) {
                System.out.println("Use format YYYY-MM-DDTHH:MM");
            }
        }
    }
}
