import java.math.BigDecimal;

public record GradeRecord(
    int gradeId,
    int registrationId,
    String studentId,
    String studentName,
    String semesterId,
    String courseId,
    String courseName,
    int credits,
    BigDecimal midtermScore,
    BigDecimal finalScore,
    BigDecimal totalScore,
    String letterGrade,
    BigDecimal gradePoint,
    String status
) {
    @Override
    public String toString() {
        String mid = midtermScore == null ? "-" : midtermScore.toPlainString();
        String fin = finalScore == null ? "-" : finalScore.toPlainString();
        String tot = totalScore == null ? "-" : totalScore.toPlainString();
        String let = letterGrade == null ? "-" : letterGrade;
        String gp = gradePoint == null ? "-" : gradePoint.toPlainString();
        return String.format("%4d  %-10s %-18s %-6s %-7s %dcr  mid=%-4s fin=%-4s tot=%-4s %-2s (%-4s) [%s]",
            gradeId, studentId,
            studentName.length() > 18 ? studentName.substring(0, 18) : studentName,
            semesterId, courseId, credits, mid, fin, tot, let, gp, status);
    }
}
