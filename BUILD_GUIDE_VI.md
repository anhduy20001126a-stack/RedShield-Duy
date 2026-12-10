# Hướng dẫn build RED SHIELD 3.1 PC Center & AI Defense

**Tác giả: Nguyễn Anh Duy**

GitHub Actions thực hiện:
1. Ghép gói nguồn và xác minh SHA-256.
2. Cài Go, .NET 10 SDK và Inno Setup trên runner Windows.
3. Chép các security/PC Center services và WPF window overlays; tích hợp bản quyền, updater, navigation và usage tracking vào ứng dụng WPF.
4. Build Office Engine và WPF; chạy AI multi-point scan, PC hardware/cache/usage-limit smoke tests và PDF smoke test.
5. Kiểm tra WPF runtime, cài đặt im lặng và khởi động ứng dụng đã cài.
6. Tạo installer Windows x64, Portable ZIP và SHA-256 sidecars.
7. Cài đặt/khởi động gói trên Windows Server 2022 và 2025.

Mở **Actions** → **Build RED SHIELD 3.1 PC Center and AI Defense Windows x64**. Tải artifact RED-SHIELD-Windows-x64 hoặc dùng GitHub Release sau khi tất cả job đạt.

**Giới hạn AI:** phân tích tĩnh lấy hash toàn bộ tệp và mẫu đa điểm head/middle/tail; quét sâu toàn bộ nội dung được chuyển cho Microsoft Defender. Bộ heuristic không phải mô hình malware ML đã được huấn luyện độc lập.
