# RED SHIELD 3.0 – Hướng dẫn AI Defense

## 1. Mục tiêu

RED SHIELD 3.0 bổ sung AI Defense Center làm lớp phân tích và điều phối bảo mật. Microsoft Defender vẫn là antivirus engine chính; RED SHIELD bổ sung giải thích, chấm điểm tín hiệu, quan sát tiến trình và quy trình phản hồi có xác nhận.

## 2. AI Defense Center

Mở mục **AI Defense Center** từ thanh điều hướng. Cửa sổ có ba khu vực:

- **Tổng quan AI**: điểm tư thế bảo mật dựa trên Defender, Real-time Protection, Firewall, lịch sử phát hiện, Controlled Folder Access và các tiến trình ở vùng lưu trữ người dùng có rủi ro.
- **Phân tích tệp**: chọn một tệp, tính SHA-256, kiểm tra PE header, chữ ký Authenticode, entropy của mẫu dữ liệu, vị trí lưu trữ và các chỉ báo script đáng ngờ.
- **AI Security Assistant**: hỏi bằng tiếng Việt. Trợ lý cục bộ giải thích dữ liệu đang hiển thị. Có thể cấu hình nhà cung cấp chat-completions tương thích OpenAI để có hội thoại tự nhiên hơn.

## 3. Cách đọc điểm rủi ro

Điểm AI Risk Engine là tổng có giới hạn của các tín hiệu có thể giải thích. Ví dụ:

- Tệp EXE/DLL không có chữ ký số: tín hiệu cần xem xét, không phải bằng chứng mã độc.
- Tệp nằm trong thư mục Temp/Startup/AppData: tăng mức cần kiểm tra; nhiều ứng dụng hợp lệ cũng sử dụng các thư mục này.
- Chỉ báo như PowerShell encoded command, DownloadString, MSHTA, scheduled task hoặc Registry Run: có thể là kỹ thuật bị lạm dụng nhưng cũng có trường hợp quản trị hợp lệ.
- Chữ ký Authenticode có chuỗi chứng thư tin cậy: tín hiệu tích cực; không thay thế kiểm tra danh tiếng, thu hồi chứng thư hoặc quét antivirus.
- Entropy cao: có thể do nén/đóng gói/mã hóa; không tự kết luận malware.

Nhãn “Nguy cơ cao” có nghĩa là cần xác minh ngay, không phải kết luận virus đã được xác nhận.

## 4. Quét và xử lý

Nút **Quét Microsoft Defender** trong AI File Analyzer sử dụng chế độ `-DisableRemediation`. RED SHIELD không yêu cầu Defender tự xử lý ngay trong lần audit này; đọc kết quả và Protection History để đưa ra quyết định tiếp theo.

Nút **Đưa vào kho cách ly** chỉ hoạt động sau khi người dùng xác nhận. Kho cách ly hiện có kiểm tra SHA-256 trước/sau khi sao chép và chuyển tệp. Có thể khôi phục từ trang Cách ly hiện tại. Không cách ly tệp hệ thống hoặc phần mềm quan trọng chỉ dựa trên điểm heuristic.

## 5. Theo dõi tiến trình

Process Watch kiểm tra theo chu kỳ 20 giây khi AI Defense Center đang mở. Nó chú ý tiến trình chạy từ Temp, AppData, Downloads và Startup. Đây là heuristic user-mode, không phải giám sát kernel hoặc antivirus thời gian thực. Đóng AI Defense Center sẽ dừng watcher.

## 6. Trợ lý AI trực tuyến và quyền riêng tư

Mặc định trợ lý chạy cục bộ. Để bật nhà cung cấp AI:

1. Nhập endpoint HTTPS tương thích OpenAI chat-completions.
2. Nhập tên model.
3. Nhập API key của chính bạn và nhấn **Lưu cấu hình AI**.
4. Bật tùy chọn cho phép gửi câu hỏi và metadata rút gọn trước khi gửi câu hỏi.

API key được bảo vệ bằng Windows DPAPI theo tài khoản Windows hiện tại. Nhà cung cấp có thể tính phí theo mức sử dụng API của bạn. RED SHIELD chỉ gửi câu hỏi và bản tóm tắt metadata đã rút gọn (điểm, trạng thái và loại tín hiệu); không gửi file bytes, nội dung tệp hoặc toàn bộ đường dẫn. Không nhập dữ liệu cá nhân hoặc bí mật vào câu hỏi.

Có thể xóa thông tin endpoint và API key trong cùng tab.

## 7. Giới hạn kỹ thuật và kiểm thử

AI Risk Engine trong 3.0 là bộ chấm điểm heuristic có giải thích, chưa phải mô hình ONNX/ML được huấn luyện trên tập dữ liệu malware đã gắn nhãn. Không quảng cáo nó là engine độc lập có thể phát hiện mọi biến thể mã độc. Microsoft Defender là nguồn phát hiện/quét malware chính.

Workflow Windows CI thực hiện build, kiểm tra PDF, kiểm tra khởi động ứng dụng đã cài và chạy AI analyzer smoke test với mẫu vô hại và mẫu script kiểm thử. CI trên Windows Server không thay thế kiểm thử thực tế trên các máy Windows 10/11 của người dùng.
