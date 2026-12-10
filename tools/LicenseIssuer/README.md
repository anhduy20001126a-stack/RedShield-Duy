# RED SHIELD License Issuer

Công cụ nội bộ để ký mã kích hoạt RED SHIELD 90 ngày. Công cụ này không được đóng gói vào ứng dụng dành cho người dùng cuối.

## Cấp mã cho một thiết bị

1. Cài .NET 10 SDK trên máy phát hành.
2. Lưu tệp private key `redshield-license-private.pem` ở nơi ngoại tuyến, có quyền truy cập hạn chế. Không commit private key lên GitHub và không gửi cho khách hàng.
3. Trên máy khách, mở RED SHIELD → Cập nhật & Bản quyền → sao chép Device ID.
4. Chạy lệnh PowerShell:

~~~powershell
dotnet run --project tools/LicenseIssuer -- issue --private-key "D:\Keys\redshield-license-private.pem" --device-id "DEVICE_ID_32_HEX"
~~~

5. Gửi token bắt đầu bằng `RS90.` cho người dùng. Token gắn với Device ID đó, phải kích hoạt trong vòng 30 ngày sau ngày phát hành. Thời hạn sử dụng 90 ngày bắt đầu tính từ lần kích hoạt hợp lệ đầu tiên.

## Bảo vệ khóa ký

Ứng dụng chỉ chứa public key ECDSA P-256. Private key không được đặt trong mã nguồn ứng dụng, GitHub repository hoặc workflow CI. Mất private key đồng nghĩa không thể cấp mã mới tương thích với các bản ứng dụng đã phát hành.

Không gửi private key cho người dùng cuối. Chỉ người phát hành phần mềm được giữ khóa này. Muốn đổi khóa, phải cập nhật public key trong `LicenseService.cs` và phát hành phiên bản mới.

## Giới hạn của bản offline

Giấy phép offline dùng chữ ký số, DPAPI và phát hiện lùi đồng hồ hệ thống. Vì không có máy chủ cấp phép trực tuyến, giải pháp không thể thu hồi tức thời hoặc bảo đảm chống được người có quyền quản trị khôi phục toàn bộ ảnh hệ thống và dữ liệu cũ.