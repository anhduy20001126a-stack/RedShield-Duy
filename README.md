# KHÁNG SINH VIRUS 4.4.0 — DUY Office Repair

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS là tiện ích Windows tập trung vào hai nhóm việc: kiểm tra/xử lý thành phần macro trong tài liệu Microsoft Office và chạy quét mã độc bằng Microsoft Defender.

## 4.4.0 — DUY Repair Edition

- Gỡ AI Defense và các thành phần AI khỏi ứng dụng.
- Bỏ hoàn toàn mã kích hoạt, Device ID, giới hạn dùng thử và theo dõi thời gian sử dụng. Bản ứng dụng miễn phí, không cần khóa kích hoạt.
- Thu gọn giao diện theo nền tảng WPF 4.1: một cửa sổ chính, thanh tiêu đề nhỏ gọn, không có nút phóng to.
- Đổi nhận diện sang nền đen/tím huyền ảo; biểu tượng ứng dụng dùng chữ **DUY** màu đen, viền tím.
- Giữ lại các phần cần thiết: bảng điều khiển, quét Microsoft Defender, sửa chữa Office, cách ly thủ công, nhật ký và cập nhật phần mềm.
- Bỏ Trung tâm PC, theo dõi ứng dụng và dọn cache không thuộc trọng tâm sản phẩm.

## Xử lý tài liệu Office

Engine có thể duyệt thư mục đã chọn và phân tích cấu trúc các gói Office Open XML như DOCX/DOCM, XLSX/XLSM và PPTX/PPTM cùng các template tương ứng.

Khi phát hiện thành phần chủ động được hỗ trợ, ứng dụng tạo một tệp sạch riêng, mở lại gói kết quả và kiểm tra độc lập rằng các thành phần VBA, XLM, ActiveX, OLE, Custom UI và chữ ký số đã được loại bỏ. Ứng dụng còn kiểm tra SHA-256 và định danh tệp gốc để xác nhận nguồn không bị thay đổi trong lúc xử lý. **Chỉ sau khi bản sạch vượt qua xác minh, ứng dụng mới tự động xóa tệp gốc tương ứng.** Người dùng được hỏi xác nhận trước khi bắt đầu thao tác hàng loạt.

Nếu tạo bản sạch thất bại, kết quả không mở/không xác minh được, nguồn đã thay đổi hoặc Windows không cho phép xóa, tệp gốc được giữ nguyên. Kết quả hiển thị riêng số bản sạch, số bản gốc đã xóa và số bản gốc được giữ lại.

### Giới hạn cần biết

- Macro Excel 4.0 (XLM), đối tượng OLE nhúng, XLSB, tài liệu Office nhị phân cũ (.DOC/.XLS/.PPT), tài liệu mã hóa, hỏng hoặc định dạng chưa hỗ trợ sẽ được giữ nguyên; ứng dụng không cố viết lại những loại này.
- Việc bỏ macro/chữ ký có thể làm mất chức năng macro hoặc chữ ký số hợp lệ. Chỉ chạy làm sạch với tài liệu mà bạn có quyền thay đổi.
- Phân tích cấu trúc macro không phải kết luận tài liệu có virus. Tệp có macro hợp lệ không đồng nghĩa an toàn; tệp không có macro cũng không được bảo đảm sạch mã độc.
- Phiên bản này tập trung vào phân tích và làm sạch các thành phần macro được hỗ trợ, chưa phải công cụ sửa mọi lỗi định dạng hoặc phục hồi tài liệu Office bị hỏng.

## Quét và xử lý mã độc

- Quét nhanh, quét toàn bộ và quét tệp/thư mục tùy chọn được giao cho **Microsoft Defender** trên Windows.
- Kết quả/quy trình khắc phục phụ thuộc vào cấu hình và chính sách Windows Security. Phần mềm không tuyên bố có engine antivirus độc lập hoặc chứng nhận phát hiện mọi loại mã độc.
- Khu cách ly riêng chỉ dùng khi người dùng chủ động chọn tệp và xác nhận. Đây không phải Windows Defender Quarantine.

## Cập nhật phần mềm

Trình cập nhật kiểm tra GitHub Releases chính thức, hiển thị phiên bản và ghi chú, xác minh SHA-256 của bộ cài trước khi mở. Việc cài đặt vẫn cần người dùng xác nhận qua Windows/UAC; ứng dụng không tự cài im lặng.

## Build và kiểm thử

Push lên nhánh main hoặc mở Pull Request vào main để chạy GitHub Actions trên Windows. Workflow xác minh source bundle, dựng Office Engine và WPF, chạy kiểm thử Go, kiểm tra giao diện, khởi động ứng dụng và tạo bộ cài x64.

Các bài test Office bao gồm:
- Tạo bản sạch thành công và chỉ xóa nguồn sau khi xác minh.
- Giữ nguyên nguồn khi tạo bản sạch thất bại.
- Bỏ qua XLM/OLE và giữ nguyên nguồn.
- Kiểm tra các điểm điều hướng Office bằng UI Automation mà không kích hoạt thao tác xóa trong smoke test.

Build thành công không phải chứng nhận độc lập về khả năng phát hiện virus. Microsoft Defender vẫn là engine quét mã độc chính.

## Chữ ký nhà phát hành

AppPublisher=Nguyễn Anh Duy là thông tin hiển thị trong bộ cài, không tự làm cho Windows tin cậy nhà phát hành. Muốn hiển thị Trusted Publisher cần chứng thư Code Signing hợp lệ do CA cấp và được Windows tin cậy. Khi không có chứng thư hợp lệ, bộ cài sẽ unsigned và Windows có thể hiển thị Unknown Publisher.
