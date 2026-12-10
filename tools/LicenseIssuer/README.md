# RED SHIELD License Issuer

Công cụ nội bộ của nhà phát hành để ký mã kích hoạt RED SHIELD 90 ngày. Công cụ này không được đóng gói vào installer người dùng.

## Phát hành mã cho một máy

1. Cài .NET 10 SDK trên máy phát hành.
2. Lưu private key \`redshield-license-private.pem\` ở vị trí ngoại tuyến, có quyền truy cập hạn chế. Không commit private key lên GitHub và không gửi cho khách hàng.
3. Mở RED SHIELD trên máy khách, vào **Cập nhật & Bản quyền**, sao chép Device ID.
4. Chạy:

\`\`\`powershell
dotnet run --project tools/LicenseIssuer -- issue --private-key "D:\Keys\redshield-license-private.pem" --device-id "DEVICE_ID_32_HEX"
\`\`\`

5. Gửi token bắt đầu bằng \`RS90.\` cho người dùng. Token chỉ dùng được trên đúng Device ID đó và phải được kích hoạt trong vòng 30 ngày từ lúc phát hành. Thời hạn 90 ngày bắt đầu khi kích hoạt.

## Quản lý khóa

Ứng dụng chỉ chứa public key ECDSA P-256. Private key không nằm trong ứng dụng hoặc workflow CI. Mất private key đồng nghĩa không thể phát hành mã mới tương thích với các bản ứng dụng hiện tại. Muốn xoay khóa, phải cập nhật public key trong \`LicenseService.cs\` và phát hành phiên bản ứng dụng mới.
