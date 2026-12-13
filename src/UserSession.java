public record UserSession(
    int userId,
    String username,
    String fullName,
    String roleName,
    String studentId,
    String lecturerId
) {
    @Override
    public String toString() {
        String extra = studentId != null ? " | student=" + studentId
                     : lecturerId != null ? " | lecturer=" + lecturerId : "";
        return fullName + " (" + username + " | " + roleName + extra + ")";
    }
}
