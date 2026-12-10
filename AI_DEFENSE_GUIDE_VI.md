# RED SHIELD 3.1 – Hướng dẫn AI Defense

## 1. AI Defense Center

Mở mục **AI Defense Center** từ thanh điều hướng. Trung tâm có Tổng quan AI, Phân tích tệp và AI Security Assistant.

## 2. Chọn tệp phổ thông hoặc thư mục

File picker có bộ lọc thực thi/script, Office/PDF, tệp nén, ảnh/media và **Tất cả tệp**. Bạn cũng có thể chọn một thư mục để chuyển trực tiếp cho Microsoft Defender.

AI File Analyzer không giải nén hoặc thực thi tệp. Không chạy thử mẫu nghi ngờ.

## 3. Phân biệt phân tích tĩnh và quét sâu

- **Phân tích tĩnh AI:** tính SHA-256 trên toàn bộ tệp, kiểm tra PE Header, chữ ký Authenticode, entropy và các chuỗi chỉ báo. Tối đa ba vùng dữ liệu, mỗi vùng 1 MiB, được lấy ở đầu, giữa và cuối tệp. Giao diện hiển thị lượng byte lấy mẫu và thời gian phân tích.
- **Quét sâu toàn mục bằng Microsoft Defender:** dùng Defender để quét nội dung của tệp hoặc thư mục đã chọn. Chế độ audit sử dụng -DisableRemediation nên không yêu cầu Defender tự xử lý phát hiện trong lần quét này. Hãy đọc kết quả và Protection History.
- **Quét & xử lý bằng Defender:** là thao tác riêng, cần xác nhận. Defender có thể cách ly hoặc xử lý theo chính sách Windows hiện tại.
- **Đưa tệp vào kho cách ly:** chỉ áp dụng cho tệp đơn lẻ đã phân tích, yêu cầu xác nhận và dùng kho cách ly hiện có để xác minh SHA-256.

Phân tích tĩnh nhanh không có nghĩa là tệp đã được quét toàn bộ bởi một antivirus engine. Tệp Office/PDF/archive có thể chứa cấu trúc hoặc đối tượng mà heuristic không giải mã. Hãy dùng Defender Full Scan hoặc quét sâu mục đã chọn khi cần kiểm tra toàn bộ nội dung.

## 4. Cách đọc điểm rủi ro

Điểm AI Risk Engine là tổng có giới hạn của các tín hiệu có thể giải thích. Tệp không ký số, nằm trong Temp/AppData/Downloads, có entropy cao hoặc chứa chuỗi quản trị như PowerShell encoded command đều có thể xuất hiện trong phần mềm hợp lệ. Những tín hiệu này không tự chứng minh tệp là mã độc.

Microsoft Defender vẫn là antivirus engine chính. AI Risk Engine hiện là heuristic có giải thích, chưa phải mô hình ML/ONNX malware được huấn luyện độc lập.

## 5. Trợ lý AI và quyền riêng tư

Trợ lý cục bộ có thể giải thích điểm bảo mật và tín hiệu hiển thị. Có thể cấu hình nhà cung cấp chat-completions tương thích OpenAI để có hội thoại tự nhiên hơn. API key được mã hóa bằng Windows DPAPI theo tài khoản hiện tại.

Chỉ bật gửi trực tuyến sau khi đọc thông báo quyền riêng tư. RED SHIELD gửi câu hỏi và metadata bảo mật đã rút gọn, không gửi nội dung tệp hay toàn bộ đường dẫn. Nhà cung cấp AI có thể tính phí API riêng.

## 6. Giám sát tiến trình

Process Watch kiểm tra tiến trình chạy từ Temp, AppData, Downloads và Startup mỗi 20 giây khi cửa sổ AI Defense mở. Đây là heuristic user-mode, không phải kernel driver hoặc antivirus thời gian thực. Giữ Defender Real-time Protection bật.
