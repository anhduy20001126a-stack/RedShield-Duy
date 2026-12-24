# KHÁNG SINH VIRUS 4.6.1 — Kiến trúc và phạm vi bảo mật

Tài liệu này mô tả cấu trúc kỹ thuật của nhánh nâng cấp Premium Dark gần vuông. Mục tiêu là phân biệt rõ giao diện, tích hợp Windows/Defender và phần rà soát tài liệu Office; ứng dụng không tự nhận có engine antivirus thời gian thực riêng.

## 1. Stack và cấu trúc

| Thành phần | Công nghệ | Trách nhiệm |
|---|---|---|
| Desktop UI | C# / WPF / XAML, .NET 10 Windows | Cửa sổ chính, điều hướng, trạng thái UI, dialog, thao tác người dùng |
| Windows Security integration | C# + Windows PowerShell 5.1 / Defender cmdlets / MpCmdRun | Đọc trạng thái Defender/Firewall, khởi chạy quick/full/custom scan, cập nhật chữ ký qua Windows |
| Office Engine | Go 1.23.2 | Kiểm tra cấu trúc Office Open XML, phân loại thành phần VBA/XLM/ActiveX/Custom UI/OLE/chữ ký và xử lý bản sạch có xác minh |
| Installer | Inno Setup 6 | Cài đặt/cập nhật ứng dụng Windows x64 |
| CI | GitHub Actions / Windows runner | Tái tạo source, áp dụng transformation, test, build, cài thử, UI Automation, checksum và Authenticode |

Các vị trí mã nguồn quan trọng:

- `source-parts/`: các phần Base64 của gói nguồn desktop gốc được workflow ghép lại.
- `scripts/apply-khang-sinh-virus-4.5-finish.ps1` và `scripts/apply-khang-sinh-virus-4.6-premium-square.ps1`: các bước chuyển thương hiệu, giao diện, cấu hình cửa sổ vuông, trang Dashboard và metadata.
- `src-overrides/Wpf/`: các partial class, dialog, shield visual, dashboard interactions và full-machine scan service được overlay vào dự án WPF.
- `src-overrides/Wpf/Services/`: dịch vụ Defender, Security Health, quarantine, scan history, update và các tích hợp Windows.
- `src-overrides/OfficeEngine/`: phần mã Go được bảo trì để kiểm tra và làm sạch tài liệu Office an toàn.
- `.github/workflows/build-redshield.yml`: luồng build Windows x64 và các smoke test.

Ghi chú bảo trì: workflow hiện tái tạo WPF source từ archive Base64 rồi áp dụng các script tuần tự. Vì vậy mọi thay đổi ở source overlay hoặc transformation phải được kiểm tra theo đúng thứ tự workflow; không nên chỉ sửa một file sinh ra sau build.

## 2. Tổ chức giao diện 4.6.1

- Cửa sổ mặc định 820 × 820 đơn vị WPF, thay đổi kích thước được và tự thu theo vùng làm việc Windows; kích thước tối thiểu giảm theo màn hình nhỏ.
- Sidebar có 8 khu vực chính: Tổng quan, Quét bảo vệ, Bảo mật Windows, Công cụ bảo vệ, Sửa lỗi Office, Khu cách ly, Nhật ký hoạt động và Cài đặt. Trợ giúp vẫn là đích điều hướng bổ sung.
- Dashboard hiển thị trạng thái lấy từ Windows, ba lựa chọn quét, QUÉT NGAY, DỪNG QUÉT khi tác vụ chạy, thời lượng, tiến trình, tóm tắt bảo mật, cập nhật và nhật ký gần đây.
- Khi cửa sổ hẹp, các chế độ quét và thẻ bảo mật đổi số cột; nội dung từng trang nằm trong vùng cuộn để không tràn/chồng lấn.
- Thiết kế dùng Navy/Black làm nền, Violet làm màu thao tác, Teal làm điểm nhấn bảo mật; hiệu ứng nền được giữ nhẹ để giảm tải UI.

## 3. Luồng tích hợp Microsoft Defender

Microsoft Defender vẫn là engine quét malware chính:

- Quét nhanh / quét đường dẫn gọi `MpCmdRun.exe` thông qua `DefenderService`.
- Quét toàn bộ máy dùng Defender PowerShell `Start-MpScan -ScanType FullScan -AsJob` trong helper được yêu cầu quyền quản trị; ứng dụng theo dõi sự kiện Defender/FullScanEndTime thay vì coi job PowerShell kết thúc là quét đã xong.
- Dừng quick/full scan dùng lệnh chính thức `MpCmdRun.exe -Scan -Cancel`. Nếu tiến trình desktop chưa elevated, Windows có thể hiện UAC để thực hiện lệnh dừng. Ứng dụng không báo đã dừng khi lệnh bị từ chối hoặc Defender không cung cấp bằng chứng trạng thái cần thiết.
- Full Scan chỉ được ghi nhận là đã dừng khi nhận được sự kiện Defender Operational 1002; nếu Defender hoàn tất ngay trước khi lệnh hủy tới, kết quả hoàn tất được ưu tiên thay vì ghi nhầm là đã hủy.
- Với custom path scan, tài liệu MpCmdRun chỉ mô tả `-Cancel` cho quick/full scan. Vì vậy ứng dụng không được tuyên bố custom scan đã dừng ở dịch vụ Defender chỉ dựa trên việc đóng tiến trình gọi; trường hợp này phải hiển thị cảnh báo cần xác minh trong Windows Security.
- Tình trạng Defender, Real-time Protection, Tamper Protection và Firewall được đọc từ các cmdlet Windows; khi không đọc được thì hiển thị trạng thái không xác định/cần kiểm tra, không tự suy diễn là được bảo vệ.

## 4. Phạm vi rà soát Office

Office Engine bổ sung kiểm tra cấu trúc tài liệu, không thay thế engine antivirus:

- Định dạng được hỗ trợ là các định dạng Office Open XML có trong danh sách mở rộng của engine (ví dụ `.docx`, `.docm`, `.xlsx`, `.xlsm`, `.pptx`, `.pptm` và các template/slideshow OOXML liên quan).
- Crawler chỉ duyệt ổ cố định và ổ tháo rời sẵn sàng; bỏ qua thư mục Windows, Recycle Bin, System Volume Information, WindowsApps và thư mục reparse point.
- Bỏ qua tài liệu rỗng và tệp lớn hơn 250 MB.
- Giới hạn crawler 250.000 tệp Office mỗi lượt. Nếu chạm ngưỡng, giao diện phải ghi rõ kết quả Office là một phần; phần ngoài giới hạn chưa được rà soát bởi Office Engine.
- Các tài liệu có VBA/XLM/ActiveX/Custom UI/chữ ký/OLE được liệt kê để người dùng xem. Không tự động sửa/xóa chỉ vì tìm thấy macro.
- Việc tạo bản sạch cần xác nhận riêng; chỉ xóa bản gốc VBA khi bản sạch được mở lại và xác minh đạt điều kiện an toàn, dấu vân tay nguồn không đổi và không rơi vào trường hợp bị loại trừ. Tệp lỗi, XLM/OLE/định dạng không hỗ trợ hoặc không xác minh được phải được giữ lại.

## 5. Responsive density và kiểm thử kích thước

Giao diện không chỉ đổi số cột theo chiều rộng. `MainWindowPremiumUx.ApplyResponsiveDensity` lưu bộ metrics gốc cho từng `FrameworkElement` trong lần đầu và áp dụng một density dựa trên cạnh ngắn của cửa sổ (`clamp(shortSide / 820, 0.72, 1.08)`). Font, margin, padding, width/height khai báo tường minh, min/max size và corner radius được tính từ metrics gốc, không nhân dồn từ giá trị đã co. Khi người dùng kéo rộng lại, các thành phần được khôi phục đúng tỷ lệ ban đầu.

UI Automation trên Windows đọc font size thật của `ProtectionStatusText`, resize cửa sổ từ khoảng 820×820 xuống 690×690, xác nhận font giảm; sau đó khôi phục kích thước và xác nhận font trở lại giá trị gốc. Test cũng chụp ảnh compact để rà soát bố cục sau resize.

## 6. Kiểm thử và tiêu chí phát hành

Workflow Windows cần qua các bước:

1. Tái tạo source và chạy validator XAML/branding/security contract.
2. Test Go và build/publish WPF.
3. Build Setup bằng Inno Setup.
4. Smoke test Office cleanup và điều kiện xóa nguồn đã xác minh.
5. Smoke test tạo báo cáo PDF tiếng Việt.
6. Kiểm tra WPF runtime, cài Setup và khởi động ứng dụng đã cài.
7. UI Automation kiểm tra cửa sổ gần vuông, các đích sidebar, Dashboard, điều hướng cuộn và chế độ quét.
8. Tạo checksum SHA-256 và kiểm tra Authenticode trước khi đưa artifact ra ngoài.

Không xem một lượt compile thành công là đủ. Chỉ giao Setup khi test khởi động sau cài đặt và UI Automation cũng thành công.

## 7. Những điều ứng dụng không tuyên bố

- Không có engine antivirus thời gian thực riêng do ứng dụng cung cấp.
- Không thay thế Microsoft Defender hoặc Windows Security Center.
- Office macro inspection không phải là phát hiện mọi loại malware và không áp dụng cho mọi định dạng Office cũ/binary.
- Không diễn giải mã thoát 0 của lệnh scan thành khẳng định chắc chắn “máy sạch”; người dùng vẫn cần đối chiếu Protection History và trạng thái Windows Security.
