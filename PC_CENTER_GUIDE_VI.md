# RED SHIELD 3.1 – PC Center, PC Health & Safe Cleanup

## 1. PC Center

Từ thanh điều hướng của RED SHIELD, chọn **PC Center**. Đây là workspace mới gồm Tổng quan, Sức khỏe máy tính, Thời gian sử dụng, Dọn cache an toàn và Hướng dẫn.

## 2. PC Health – Đánh giá sức khỏe máy tính

Chọn **Sức khỏe máy tính → Quét lại toàn diện**. RED SHIELD đọc tên máy, Windows, CPU, số logical processors, RAM, ổ đĩa, uptime, mục startup cơ bản, trạng thái Defender/Real-time Protection/Firewall và lịch sử phát hiện còn hoạt động.

Điểm PC Health được tính theo các quy tắc minh bạch: trừ điểm khi bộ nhớ gần đầy, ổ đĩa gần hết dung lượng, Defender/Firewall có vấn đề, dữ liệu nhận diện đã cũ hoặc Defender báo còn mối đe dọa. Mỗi vấn đề có mô tả và hướng khắc phục.

**Giới hạn:** đây là checklist về tư thế bảo mật và bảo trì dựa trên dữ liệu Windows đọc được, không phải benchmark tốc độ CPU/GPU, không kiểm tra mọi driver/firmware và không chứng nhận máy tính sạch.

## 3. Thời gian ứng dụng và thiết bị

RED SHIELD lấy tiến trình đang có cửa sổ foreground và trạng thái idle của Windows theo chu kỳ 5 giây. Số liệu được cộng dồn theo ngày và lưu cục bộ trong thư mục LocalAppData/RedShield/Usage.

- Chỉ lưu đường dẫn/tên executable và thời lượng đã dùng.
- Không thu thập tiêu đề cửa sổ, thao tác bàn phím, URL, nội dung tài liệu hoặc ảnh màn hình.
- Nếu Windows idle từ 2 phút trở lên, thời gian không được tính.
- Theo dõi chỉ hoạt động khi tiến trình RED SHIELD đang chạy. Đóng RED SHIELD thì bộ theo dõi dừng; đây không phải parental-control service giám sát 24/7.

## 4. Dọn cache an toàn

Chọn **Dọn cache an toàn → Phân tích cache** để xem trước. Phiên bản 3.1 chỉ xem xét:
- Tệp .tmp, .temp, .cache trong Windows user Temp cũ hơn 7 ngày.
- DirectX Shader Cache cũ hơn 24 giờ.
- Cache nội dung Edge/Chrome trong thư mục Cache_Data cũ hơn 24 giờ.

RED SHIELD bỏ qua tệp còn mới, file đang khóa/không đủ quyền và reparse point/symlink. Trước khi xóa, phải xác nhận số tệp và dung lượng trong hộp thoại. Sau khi dọn, tệp cache sẽ được ứng dụng tạo lại khi cần.

Không quét/xóa Documents, Desktop, Downloads, Recycle Bin, cookie, lịch sử duyệt web, mật khẩu, dữ liệu đăng nhập hay thư mục hồ sơ trình duyệt. Các thư mục và cache hiện tại có thể không được dọn hết nếu tệp đang sử dụng.

## 5. AI Defense – chọn tệp phổ thông và quét sâu

AI File Analyzer hỗ trợ bộ lọc theo nhóm tệp thực thi/script, Office/PDF, tệp nén, ảnh/media và **Tất cả tệp**. Có thể chọn cả thư mục để chuyển sang Microsoft Defender quét sâu.

Phân biệt hai cơ chế:

- **Phân tích tĩnh AI:** tính SHA-256 trên toàn bộ tệp và lấy tối đa 3 mẫu 1 MiB ở đầu/giữa/cuối để kiểm tra heuristic, chữ ký và entropy. Đây là bước triage nhanh, không đọc/giải nén mọi cấu trúc bên trong.
- **Quét sâu toàn mục bằng Microsoft Defender:** chuyển tệp hoặc thư mục đã chọn cho Defender scan. Chế độ audit dùng -DisableRemediation, tức không yêu cầu Defender tự xử lý phát hiện trong lần quét này; người dùng xem kết quả rồi quyết định.
- **Quét & xử lý:** yêu cầu riêng và phải xác nhận; nếu Defender phát hiện mối đe dọa, chính sách của Defender có thể cách ly/xử lý.

Một tệp Office/PDF/ZIP hoặc ảnh có thể được băm và lấy mẫu tĩnh nhưng kết quả heuristic không phân tích toàn bộ cấu trúc tài liệu/archive. Dùng Defender để quét sâu. Không coi điểm heuristic là xác nhận virus.

## 6. Khởi động

Để bắt đầu: mở PC Center, chạy đánh giá sức khỏe, xem hướng khắc phục, mở AI Defense khi cần phân tích một tệp và chạy quét sâu Defender nếu cần kiểm tra toàn bộ nội dung. Dọn cache chỉ sau khi xem trước dung lượng và xác nhận.
