# Hướng dẫn build RED SHIELD 2.0

**Tác giả: Nguyễn Anh Duy**

Mỗi lần đẩy commit lên `main`, GitHub Actions sẽ:

1. Ghép và kiểm tra SHA-256 gói nguồn.
2. Cài Go, .NET 10 SDK và Inno Setup trên runner Windows.
3. Chạy `go test ./...`, publish WPF cho `win-x64` và tạo Setup bằng Inno Setup.
4. Đưa `RedShield_2.0.0_Setup_x64.exe`, file SHA-256 và gói Portable vào Actions Artifacts.

Mở tab **Actions**, chọn workflow **Build RED SHIELD 2.0 Windows x64** và xem trạng thái. Khi workflow thành công, tải artifact `RED-SHIELD-2.0.0-Windows-x64` trong phần Artifacts của lần chạy.