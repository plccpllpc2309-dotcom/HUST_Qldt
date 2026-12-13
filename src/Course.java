import java.math.BigDecimal;

public record Course(
    String courseId,
    String courseName,
    int facultyId,
    int credits,
    BigDecimal midtermWeight,
    BigDecimal finalWeight
) {
    @Override
    public String toString() {
        return String.format("%-8s %-34s %2d cr  weights: %.2f / %.2f",
            courseId, courseName, credits, midtermWeight, finalWeight);
    }
}
