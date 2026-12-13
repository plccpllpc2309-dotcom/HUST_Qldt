public record ClassSection(
    int sectionId,
    String sectionCode,
    String semesterId,
    String courseId,
    String courseName,
    int credits,
    String lecturerName,
    String roomId,
    int enrolledCount,
    int maxCapacity,
    String scheduleText,
    String status
) {
    @Override
    public String toString() {
        return String.format("%4d  %-7s %-6s %-7s %-24s %dcr  %-18s %-7s %2d/%-2d  %-16s %s",
            sectionId, sectionCode, semesterId, courseId,
            courseName.length() > 24 ? courseName.substring(0, 24) : courseName,
            credits,
            lecturerName.length() > 18 ? lecturerName.substring(0, 18) : lecturerName,
            roomId, enrolledCount, maxCapacity, scheduleText, status);
    }
}
