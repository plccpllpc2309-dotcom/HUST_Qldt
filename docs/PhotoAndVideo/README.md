# Template Thư Mục Ảnh Chụp & Video Minh Chứng

Thư mục này dùng để lưu ảnh chụp màn hình kết quả chạy thực tế cho **60 câu lệnh cá nhân** (`20 câu × 3 thành viên`) và ghi chú nơi nộp các video minh chứng.

## Cấu trúc thư mục chuẩn

```text
docs/PhotoAndVideo/
├── BuiDucSon/Photo/       # Bùi Đức Sơn (202417193): 1.png .. 20-2.png (25 ảnh)
├── PhamDucGiaBao/Photo/   # Phạm Đức Gia Bảo (202417101): query_01.png .. query_20.png (20 ảnh)
└── PhamLeCong/            # Phạm Lê Công (202417102): query_1.png .. query_20_2.png (21 ảnh)
```

## Quy ước đặt tên file

- **Ảnh chụp kết quả từng câu**: Đã khớp trực tiếp với `\screenshotbox` trong `docs/Bao_Cao_Bai_Tap_Lon.tex` và `docs/Database_Lab_Report.tex` (`67` ảnh).
- **Câu 20 (Backup/Restore)**: chụp đầy đủ lệnh `pg_dump`, `psql -d kiemtra -f ...`, và đối chiếu `SELECT COUNT(*)` trên cả `academic_mgmt` và `kiemtra`.

## Lưu ý về Video (không commit lên Git)

Các file video `.mp4` / `.mkv` / `.mov` / `.avi` đã được loại trừ qua `.gitignore` để giữ repository gọn nhẹ. Khi nộp bài trước hạn **23h59 ngày 25/12**, nộp kèm ngoài Git:

1. 3 video quay màn hình cá nhân chạy 20 câu lệnh (`202417193.mp4`, `202417101.mp4`, `202417102.mp4`).
2. 1 video demo nhóm chạy chương trình Java JDBC trên Terminal (`group_java_demo.mp4`).
