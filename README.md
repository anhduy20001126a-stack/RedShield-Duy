# KHÁNG SINH VIRUS 4.5.0 — Office Repair & Virus Protection

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS 4.5.0 tập trung vào hai nhóm công việc thực tế trên Windows: **quét mã độc bằng Microsoft Defender** và **kiểm tra/làm sạch macro trong tài liệu Microsoft Office được hỗ trợ**. Phần mềm miễn phí trọn đời; không cần mã kích hoạt, không có Device ID trả phí và không hết hạn.

## Điểm mới trong 4.5.0

- **Biểu tượng chữ D 3D:** mặt chữ đen, cạnh nổi tím/lavender, hiệu ứng hạt virus màu tím tan ra; file ICO nhiều kích thước có nền alpha trong suốt, không có tấm nền vuông.
- **Đổi tên ứng dụng trên Windows:** file chạy là `KhangSinhVirus.exe`, tên sản phẩm/tiêu đề cửa sổ là KHÁNG SINH VIRUS; giữ AppId và thư mục cài hiện tại để nâng cấp tại chỗ. Shortcut Desktop vẫn tên DUY.
- **Khiên chuyển động khi quét:** hai vòng quỹ đạo quay ngược chiều với tốc độ khác nhau; lõi khiên co giãn theo trục dọc để tạo cảm giác lật 3D. Khi bắt đầu quét, chuyển động tăng tốc; có nút Hủy ngay trên trang tổng quan.
- **Quét toàn máy (virus + macro):** chạy Microsoft Defender Full Scan, sau đó Office Engine duyệt tài liệu Office trên mọi ổ cố định/tháo rời đang sẵn sàng. Office crawler có giới hạn 250.000 tệp mỗi lượt và báo rõ nếu chạm giới hạn; ổ mạng và ổ quang không thuộc phạm vi này.
- **Hỏi trước khi làm sạch Office:** sau khi quét, nếu có tài liệu đủ điều kiện (VBA/ActiveX/Custom UI được hỗ trợ, không có XLM/OLE hoặc lỗi đọc), ứng dụng hỏi bạn có muốn tạo bản sạch không. Bản sao được mở lại và xác minh trước khi xóa tệp VBA gốc; nếu không đạt, tệp gốc được giữ lại.
- **Phân biệt mã độc và macro:** macro hợp lệ không mặc nhiên là virus. Microsoft Defender xử lý tệp bị nhận diện mã độc theo chính sách Windows hiện tại; phần mềm không tạo bản sao của tệp thực thi bị nghi nhiễm. Office Engine chỉ tạo bản tài liệu đã gỡ các thành phần chủ động được hỗ trợ.
- **Hộp thoại cùng giao diện:** các hộp thông báo và xác nhận dùng cửa sổ riêng với font Segoe UI, nền đen tím, nút tím/lavender; không còn hộp thoại MessageBox mặc định cho thông báo trong cửa sổ chính.
- **Giữ bản miễn phí trọn đời:** không có mã kích hoạt, không có hạn sử dụng; không đưa AI Defense hoặc Trung tâm PC trở lại.


## Chức năng cốt lõi

### 1. Quét virus

- Quét nhanh, quét toàn bộ hoặc quét mục tiêu tùy chỉnh thông qua Microsoft Defender.
- Báo kết quả, mã thoát và hướng dẫn kiểm tra Windows Security / Protection history.
- Ứng dụng không thay thế engine Microsoft Defender và không tuyên bố mã thoát 0 là chứng nhận file sạch.

### 2. Sửa lỗi / làm sạch tài liệu Office

- Quét thư mục và tài liệu Office Open XML được hỗ trợ, gồm Word, Excel và PowerPoint.
- Phân tích VBA, Excel 4.0/XLM, ActiveX, OLE, chữ ký và external links ở mức cấu trúc gói tài liệu.
- Tạo bản sao đã chuẩn hóa và gỡ các thành phần chủ động được hỗ trợ; kiểm tra lại bản mới trước khi xử lý file gốc.
- Xóa file gốc chỉ trong trường hợp VBA được xử lý thành công và mọi bước xác minh cuối cùng đều đạt. File không hỗ trợ hoặc có thành phần cần kiểm tra riêng không bị xóa tự động.

**Giới hạn quan trọng:** 4.5.0 chưa phải công cụ khôi phục mọi tài liệu Office bị hỏng. Tính năng hiện có tập trung vào kiểm tra cấu trúc và làm sạch macro trong các định dạng Open XML được hỗ trợ; không thể đảm bảo phục hồi nội dung của file bị hỏng, mã hóa, thiếu thành phần hoặc định dạng Office nhị phân cũ (.doc/.xls/.ppt). Các tài liệu quan trọng nên được sao lưu trước khi xử lý.

### 3. Bảo mật Windows, khu cách ly và nhật ký

- Đọc trạng thái Microsoft Defender, Firewall và một số cấu hình Windows Security.
- Công cụ Khu cách ly là luồng riêng có xác nhận người dùng; không âm thầm thay đổi chính sách bảo mật Windows.
- Nhật ký hiển thị tiến trình và kết quả xử lý trong ứng dụng.

## Quy tắc xóa file gốc

1. Ghi lại SHA-256 của file gốc trước khi bắt đầu làm sạch.
2. Dùng Office Engine tạo bản sạch ở cùng thư mục, với phần mở rộng không macro tương ứng.
3. Mở lại bản sạch và kiểm tra các thành phần VBA, XLM, ActiveX, Custom UI, chữ ký và OLE.
4. Tính lại SHA-256 của file gốc. Nếu file đã bị thay đổi, dừng và giữ file gốc.
5. Chỉ khi các bước trên đạt mới xóa file gốc có VBA. Nếu bất kỳ bước nào thất bại, file gốc được giữ lại và lý do được ghi trong kết quả.

Việc phát hiện macro **không đồng nghĩa** tài liệu bị nhiễm virus; macro hợp lệ cũng có thể bị loại khỏi bản sạch. Hãy chỉ xử lý các tệp mà bạn có quyền quản lý và luôn kiểm tra bản sạch trước khi sử dụng.

## Build và kiểm thử

Push vào `main` hoặc chạy GitHub Actions → **Build KHÁNG SINH VIRUS 4.5.0 · Office Repair Windows x64**. Workflow dựng ứng dụng Windows x64, chạy UI validation, kiểm thử Go cho thao tác xóa an toàn, kiểm tra cài đặt/khởi động và kiểm thử tương thích Windows Server 2022/2025.

Release bao gồm bộ cài, bản portable và checksum SHA-256. CI thành công không phải chứng nhận bảo mật độc lập. Bộ cài có thể hiện Unknown Publisher nếu repository chưa cấu hình chứng thư ký mã hợp lệ.

## Publisher và Authenticode

`AppPublisher=Nguyễn Anh Duy` chỉ là thông tin nhà phát hành hiển thị trong bộ cài, không tự làm Windows tin cậy ứng dụng. Để được nhận diện là nhà phát hành đáng tin cậy, cần chứng thư Code Signing hợp lệ do CA cấp và được Windows đích tin cậy.

Secrets dùng cho GitHub Actions (không bắt buộc):
- `RED_SHIELD_SIGNING_CERT_BASE64`: nội dung PFX hợp lệ đã mã hóa Base64.
- `RED_SHIELD_SIGNING_CERT_PASSWORD`: mật khẩu PFX.

Không có chứng thư hợp lệ thì release sẽ được công bố không ký; Windows có thể hiển thị Unknown Publisher.
