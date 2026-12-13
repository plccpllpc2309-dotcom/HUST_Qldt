import java.time.LocalDateTime;

public record AuditLog(
    int logId,
    String tableName,
    String action,
    String recordId,
    Integer actorUserId,
    String detail,
    LocalDateTime createdAt
) {
    @Override
    public String toString() {
        String actor = actorUserId == null ? "-" : actorUserId.toString();
        return String.format("%5d  %-15s %-6s id=%-6s actor=%-4s %s | %s",
            logId, tableName, action, recordId, actor, createdAt, detail);
    }
}
