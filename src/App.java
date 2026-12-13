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
            System.out.println("Connected as " + c.getMetaData().getUserName());
            AuthDao authDao = new AuthDao(c);
            AcademicDao academicDao = new AcademicDao(c);
            RegistrationDao regDao = new RegistrationDao(c);
            GradeDao gradeDao = new GradeDao(c);
            FinanceDao financeDao = new FinanceDao(c);
            AdminDao adminDao = new AdminDao(c);

            while (true) {
                System.out.println("\n===== HUST ACADEMIC MANAGEMENT SYSTEM (QLDT) =====");
                String username = readLine("Username (empty to exit): ");
                if (username.isEmpty()) {
                    System.out.println("Bye");
                    return;
                }
                String password = readLine("Password: ");
                UserSession session = authDao.login(username, password);
                if (session == null) {
                    System.out.println("Invalid credentials or inactive account");
                    continue;
                }
                System.out.println("Logged in: " + session);
                switch (session.roleName()) {
                    case "STUDENT" -> studentMenu(session, regDao, gradeDao, financeDao);
                    case "LECTURER" -> lecturerMenu(session, gradeDao);
                    case "ACADEMIC_AFFAIRS", "FACULTY_STAFF" -> academicMenu(session, academicDao, gradeDao);
                    case "FINANCE" -> financeMenu(session, academicDao, financeDao);
                    case "ADMIN" -> adminMenu(session, adminDao);
                    default -> System.out.println("Unsupported role: " + session.roleName());
                }
                authDao.clearSessionUser();
            }
        } catch (SQLException e) {
            System.out.println("Cannot connect: " + e.getMessage());
        }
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
                        String pass = readLine("password: ");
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
