# KHÁNG SINH VIRUS 4.4.2 — Office Repair & Virus Protection

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS 4.4.2 tập trung vào hai nhóm công việc thực tế trên Windows: **quét mã độc bằng Microsoft Defender** và **kiểm tra/làm sạch macro trong tài liệu Microsoft Office được hỗ trợ**. Phần mềm miễn phí trọn đời; không cần mã kích hoạt, không có Device ID trả phí và không hết hạn.

## Điểm mới trong 4.4.2

- **Menu cuộn bằng bánh xe chuột:** danh sách điều hướng nằm trong ScrollViewer riêng; cuộn dọc bằng bánh xe và các thanh cuộn trong ứng dụng dùng tông tím trên nền tối, độc lập với vùng nội dung chính.
- **Tăng độ rõ của DUY:** icon nhiều kích cỡ (16/32/48/256 px), nền alpha trong suốt, chữ đen với hai lớp viền tím; logo trong ứng dụng dùng viền tím rõ thay vì chỉ đổ bóng mờ.
- **Sửa tương phản:** tên Microsoft Defender và đồng hồ quét được đổi sang màu sáng để không chìm trên nền tối.
- **Biểu tượng DUY trong suốt:** chữ DUY đen kiểu đậm, hai lớp viền tím/lavender rõ hơn, icon ICO nhiều kích thước; không có nền vuông hay ô trắng, shortcut Desktop mang tên DUY.
- **Màn hình gọn hơn:** tập trung vào Trang chủ, Quét virus, Sửa lỗi Office và các mục cần thiết để xem nhật ký/khu cách ly; bỏ AI Defense và Trung tâm PC.
- **Giao diện đen–tím:** nền tối huyền ảo, điểm nhấn tím/lavender và biểu tượng chữ **DUY** màu đen, viền tím.
- **Tập trung tính năng:** giữ Dashboard, Quét virus, Sửa lỗi Office, Bảo mật Windows, Khu cách ly và Nhật ký. Đã gỡ AI Defense và Trung tâm PC khỏi bản build.
- **Không có phí kích hoạt:** giữ cơ chế miễn phí trọn đời đã có ở 4.3.x; không yêu cầu mã hoặc đăng ký thiết bị.
- **Xử lý macro theo nguyên tắc xác minh trước khi xóa:** nếu file có VBA và engine tạo được bản sạch, mở lại kiểm tra thành công, không còn VBA/XLM/ActiveX/Custom UI/chữ ký/OLE được nhận diện và dấu vân tay file gốc không thay đổi, chương trình mới xóa file gốc.
- **Giữ file khi không an toàn:** file lỗi, không đọc/ghi được, bản sạch không vượt qua xác minh, file có XLM/OLE cần xử lý riêng hoặc file gốc thay đổi trong lúc quét sẽ được giữ nguyên. Kết quả báo riêng số file đã xóa và số file được giữ lại.
- **Bản sạch dùng định dạng Office không macro:** ví dụ DOCM thành DOCX, XLSM thành XLSX, PPTM thành PPTX. Kiểm tra kỹ đường dẫn bản sạch trước khi tiếp tục làm việc.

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

**Giới hạn quan trọng:** 4.4.2 chưa phải công cụ khôi phục mọi tài liệu Office bị hỏng. Tính năng hiện có tập trung vào kiểm tra cấu trúc và làm sạch macro trong các định dạng Open XML được hỗ trợ; không thể đảm bảo phục hồi nội dung của file bị hỏng, mã hóa, thiếu thành phần hoặc định dạng Office nhị phân cũ (.doc/.xls/.ppt). Các tài liệu quan trọng nên được sao lưu trước khi xử lý.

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

Push vào `main` hoặc chạy GitHub Actions → **Build KHÁNG SINH VIRUS 4.4.2 · Office Repair Windows x64**. Workflow dựng ứng dụng Windows x64, chạy UI validation, kiểm thử Go cho thao tác xóa an toàn, kiểm tra cài đặt/khởi động và kiểm thử tương thích Windows Server 2022/2025.

Release bao gồm bộ cài, bản portable và checksum SHA-256. CI thành công không phải chứng nhận bảo mật độc lập. Bộ cài có thể hiện Unknown Publisher nếu repository chưa cấu hình chứng thư ký mã hợp lệ.

## Publisher và Authenticode

`AppPublisher=Nguyễn Anh Duy` chỉ là thông tin nhà phát hành hiển thị trong bộ cài, không tự làm Windows tin cậy ứng dụng. Để được nhận diện là nhà phát hành đáng tin cậy, cần chứng thư Code Signing hợp lệ do CA cấp và được Windows đích tin cậy.

Secrets dùng cho GitHub Actions (không bắt buộc):
- `RED_SHIELD_SIGNING_CERT_BASE64`: nội dung PFX hợp lệ đã mã hóa Base64.
- `RED_SHIELD_SIGNING_CERT_PASSWORD`: mật khẩu PFX.

Không có chứng thư hợp lệ thì release sẽ được công bố không ký; Windows có thể hiển thị Unknown Publisher.
