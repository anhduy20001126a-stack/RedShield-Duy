# Hướng dẫn build RED SHIELD 3.0 AI Defense

**Tác giả: Nguyễn Anh Duy**

Mỗi lần đẩy commit lên `main`, GitHub Actions sẽ:

1. Ghép gói nguồn từ 24 phần Base64 và xác minh SHA-256.
2. Cài Go, .NET 10 SDK và Inno Setup trên runner Windows.
3. Chép các service bảo mật và AI Defense vào WPF project, tích hợp trang AI Defense Center và bản quyền.
4. Chạy build, kiểm thử PDF, chạy AI analyzer smoke test (mẫu văn bản vô hại và mẫu script đáng ngờ), kiểm tra khởi động WPF và cài đặt im lặng.
5. Tạo `RedShield_3.0.0_Setup_x64.exe`, file SHA-256 và gói Portable.
6. Khi cập nhật `main` hoặc tạo tag phiên bản mới, workflow phát hành GitHub Release tương ứng.

Mở tab **Actions**, chọn workflow **Build RED SHIELD 3.0 AI Defense Windows x64** và xem trạng thái. Tải artifact `RED-SHIELD-Windows-x64` trong lần chạy thành công hoặc dùng GitHub Release chính thức.

**Lưu ý về AI:** AI Risk Engine hiện là bộ chấm điểm heuristic có giải thích và tích hợp Microsoft Defender; chưa phải mô hình malware detection ONNX/ML được huấn luyện độc lập. Process Watch là giám sát user-mode khi AI Defense Center mở, không thay thế Defender Real-time Protection.
