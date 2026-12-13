public record TuitionSummary(
    int tuitionId,
    String studentId,
    String studentName,
    String semesterId,
    int totalCredits,
    long ratePerCredit,
    long totalAmount,
    long paidAmount,
    long remainingDebt,
    String status
) {
    @Override
    public String toString() {
        return String.format("%4d  %-10s %-18s %-6s %2dcr  total=%,11d  paid=%,11d  debt=%,11d  %s",
            tuitionId, studentId,
            studentName.length() > 18 ? studentName.substring(0, 18) : studentName,
            semesterId, totalCredits, totalAmount, paidAmount, remainingDebt, status);
    }
}
