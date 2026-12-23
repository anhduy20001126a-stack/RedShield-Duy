# KHÁNG SINH VIRUS 4.6.0 — Premium Dark Windows Security

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS 4.6.0 tập trung vào hai nhóm công việc thực tế trên Windows: **quét mã độc bằng Microsoft Defender** và **kiểm tra/làm sạch macro trong tài liệu Microsoft Office được hỗ trợ**. Phần mềm miễn phí trọn đời; không cần mã kích hoạt, không có Device ID trả phí và không hết hạn.

## Kiến trúc và phạm vi kỹ thuật

Xem [ARCHITECTURE_AND_SECURITY_SCOPE_VI.md](ARCHITECTURE_AND_SECURITY_SCOPE_VI.md) để biết cấu trúc WPF/.NET 10, C# Windows services, Go Office Engine, luồng Microsoft Defender, phạm vi tài liệu được hỗ trợ và giới hạn rà soát.

## Điểm mới trong 4.6.0

- **Giao diện gần vuông, thích ứng:** mặc định 820 × 820 px; tự thu theo vùng làm việc Windows, có thể thay đổi kích thước và chuyển số cột theo chiều rộng thực tế.
- **Dashboard bảo mật trực tiếp:** hiển thị trạng thái từ Microsoft Defender/Windows Firewall, ba chế độ quét, QUÉT NGAY, tiến trình, cảnh báo, cập nhật và hoạt động gần đây.
- **Đồng bộ luồng quét:** nút quét trên Dashboard dùng chung các handler và CancellationToken của trang Quét bảo vệ; nút DỪNG chỉ hiện khi tác vụ chạy.
- **Premium Dark:** nền Navy/Black, Violet cho thao tác, Teal cho điểm nhấn bảo mật; giảm bóng và chuyển động nền để ưu tiên hiệu năng.
- **Cài đặt:** đổi tên trang cập nhật hiện hữu thành Cài đặt, giữ nguyên quy trình kiểm tra GitHub Releases, xác minh SHA-256 và yêu cầu UAC.
- **Giữ nguyên các trang và nghiệp vụ:** Bảo mật Windows, Công cụ bảo vệ, Office, Khu cách ly, Nhật ký và Help vẫn dùng lại dịch vụ hiện có.
- **Giới hạn crawler Office minh bạch:** rà soát tối đa 250.000 tài liệu mỗi lượt; bỏ qua thư mục hệ điều hành/reparse point và tệp lớn hơn 250 MB. Nếu đạt ngưỡng, Dashboard/kết quả ghi rõ phạm vi Office chỉ là một phần.

### Phạm vi trạng thái bảo mật
- Trạng thái Defender, Real-time Protection, Tamper Protection, Controlled Folder Access, phiên bản chữ ký và Windows Firewall được đọc từ Windows Security; khi không đọc được sẽ hiển thị Không xác định/Cần kiểm tra.
- Dashboard không tự tuyên bố KHÁNG SINH VIRUS có engine realtime riêng. Microsoft Defender vẫn là engine quét malware.
- Office Engine chỉ kiểm tra cấu trúc và macro của các định dạng Office Open XML được hỗ trợ; đây không phải một antivirus engine.

## Điểm mới trong 4.5.2

- **Dừng quét toàn bộ máy:** nút DỪNG dùng chung cơ chế hủy, gửi lệnh hủy chính thức đến Microsoft Defender qua MpCmdRun và kết thúc tiến trình rà soát Office; khi đang thay thế bản sạch Office, nút tạm khóa để tránh ngắt giao dịch tệp giữa chừng.
- **Nhận diện góc trái tinh giản:** bỏ wordmark DUY, dùng một chữ D duy nhất ở thanh tiêu đề và sidebar bằng Segoe UI ExtraBold cùng font với tên phần mềm.
- **Chỉ một dòng tác giả trong giao diện:** giữ dòng ghi công ở sidebar; bỏ dòng lặp tại footer và dòng tác giả trong nhật ký khởi động.

- **Sửa lại trải nghiệm quét:** chế độ Toàn bộ máy + Office nằm ngay trong nhóm chọn phạm vi, không còn nút nổi chồng lên giao diện.
- **Đồng bộ trạng thái:** mục tiêu đang quét, tiến trình và kết quả gần nhất được cập nhật cùng nhau; không để trạng thái cũ của lần quét trước nằm cạnh trạng thái mới.
- **Điều hướng đúng vị trí:** khi mở trang Quét bảo vệ, nội dung tự trở về đầu trang thay vì giữ vị trí cuộn cũ.
- **Tinh chỉnh giao diện:** giảm viền trắng gắt trên thẻ, thống nhất màu tím dịu hơn và tăng khoảng thở cho vùng quét.
- **Khiên D có chuyển động nền:** hiệu ứng idle chuyển động nhẹ khi chờ và tăng tốc/độ sâu 3D khi tác vụ quét đang chạy.

## Điểm mới trong 4.5.1

- **Tinh chỉnh trải nghiệm quét:** tích hợp chế độ quét toàn máy vào nhóm chọn phạm vi, tự đưa trang quét về đầu và đồng bộ mục tiêu/tiến trình/kết quả.
- **Làm mới hiệu ứng:** khiên có chuyển động nền nhẹ khi chờ, tăng tốc và chiều sâu khi quét.
- **Menu cuộn bằng bánh xe thật:** sự kiện PreviewMouseWheel được bắt ở cấp cửa sổ với `handledEventsToo`, sau đó chỉ chuyển tới menu khi con trỏ nằm trên sidebar. Control con không thể âm thầm nuốt sự kiện khiến phần menu đứng yên.
- **Thanh cuộn gọn hơn:** track/thumb tím mảnh 6 px, giảm chiều cao và khoảng cách các mục điều hướng, thu gọn thẻ trạng thái Defender ở sidebar.
- **Kiểm thử cuộn trên Windows:** smoke test đưa con trỏ vào sidebar và phát sự kiện bánh xe chuột Windows thật, xác nhận phần trăm cuộn thay đổi trước khi phát hành.
- **Giao diện đen–tím và miễn phí trọn đời:** giữ định hướng từ bản 4.4.2; không có AI Defense, PC Center hay phí kích hoạt.
- **Tập trung tính năng:** giữ Dashboard, Quét virus, Sửa lỗi Office, Bảo mật Windows, Khu cách ly và Nhật ký.
- **Xử lý macro theo nguyên tắc xác minh trước khi xóa:** nếu file có VBA và engine tạo được bản sạch, mở lại kiểm tra thành công, không còn VBA/XLM/ActiveX/Custom UI/chữ ký/OLE được nhận diện và dấu vân tay file gốc không thay đổi, chương trình mới xóa file gốc.
- **Giữ file khi không an toàn:** file lỗi, không đọc/ghi được, bản sạch không vượt qua xác minh, file có XLM/OLE cần xử lý riêng hoặc file gốc thay đổi trong lúc quét sẽ được giữ nguyên.

## 4.5.0 — Quét toàn bộ máy và nhận diện DUY

- Biểu tượng Windows đổi thành một chữ **D** duy nhất, có chiều sâu 3D, viền tím và nền trong suốt.
- Tên executable và thông tin ứng dụng Windows chuyển thành `KhangSinhVirus.exe` / **KHÁNG SINH VIRUS** để tránh tiếp tục hiển thị RedShield trong thanh tác vụ và mục ứng dụng đã cài.
- Khi quét, biểu tượng khiên vector có hiệu ứng phối cảnh, vòng quỹ đạo và chuyển động tím.
- Chế độ **Toàn bộ máy + Office** yêu cầu quyền quản trị để chạy Microsoft Defender Full Scan, đồng thời rà soát tài liệu Office Open XML trên ổ đĩa cố định và ổ di động.
- Sau khi rà soát macro, ứng dụng hỏi trước khi tạo bản sạch. Chỉ tệp VBA có bản sạch mở lại và xác minh đạt, đồng thời SHA-256 nguồn không thay đổi, mới được xóa. XLM/OLE, tài liệu lỗi và nguồn không xác minh được sẽ được giữ lại.
- Hộp thoại trong ứng dụng dùng giao diện tối–tím và Segoe UI thay cho MessageBox mặc định của Windows.

**Phạm vi quét tài liệu:** phần nhận diện macro toàn máy tập trung vào Word/Excel/PowerPoint dạng Open XML được hỗ trợ. Các định dạng Office nhị phân cũ, tài liệu mã hóa hoặc tệp hỏng có thể không được phân tích; Microsoft Defender vẫn là thành phần quét mã độc chính. Quét Defender toàn máy cần chấp thuận UAC và thời gian hoàn tất phụ thuộc lượng dữ liệu.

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

Push vào `main` hoặc chạy GitHub Actions → **Build KHÁNG SINH VIRUS 4.6.0 · Office Repair Windows x64**. Workflow dựng ứng dụng Windows x64, chạy UI validation, kiểm thử Go cho thao tác xóa an toàn, kiểm tra cài đặt/khởi động và kiểm thử tương thích Windows Server 2022/2025.

Release bao gồm bộ cài, bản portable và checksum SHA-256. CI thành công không phải chứng nhận bảo mật độc lập. Bộ cài có thể hiện Unknown Publisher nếu repository chưa cấu hình chứng thư ký mã hợp lệ.

## Publisher và Authenticode

`AppPublisher=Nguyễn Anh Duy` chỉ là thông tin nhà phát hành hiển thị trong bộ cài, không tự làm Windows tin cậy ứng dụng. Để được nhận diện là nhà phát hành đáng tin cậy, cần chứng thư Code Signing hợp lệ do CA cấp và được Windows đích tin cậy.

Secrets dùng cho GitHub Actions (không bắt buộc):
- `RED_SHIELD_SIGNING_CERT_BASE64`: nội dung PFX hợp lệ đã mã hóa Base64.
- `RED_SHIELD_SIGNING_CERT_PASSWORD`: mật khẩu PFX.

Không có chứng thư hợp lệ thì release sẽ được công bố không ký; Windows có thể hiển thị Unknown Publisher.
