# Đối chiếu RED SHIELD 3.8.0 với Bkav Pro

**Tác giả RED SHIELD: Nguyễn Anh Duy**  
**Phạm vi rà soát: 15/12/2026**

Tài liệu này đối chiếu các thông tin Bkav công bố công khai với phạm vi RED SHIELD 3.8.0 được mô tả trong README và mã nguồn duy trì của dự án. Đây không phải phép thử độc lập về tỷ lệ phát hiện, hiệu năng hay chất lượng bảo vệ của hai sản phẩm. Tính năng thương mại có thể thay đổi theo phiên bản, gói bản quyền và cấu hình Windows.

## 1. Bài học về cấu trúc giao diện

Các ảnh giao diện Bkav Pro do hãng công bố thể hiện cách tổ chức nhất quán:

- **Trang Quét:** chọn Quét nhanh, Toàn bộ máy hoặc Chọn thư mục; phần thiết lập nâng cao và lịch quét được đặt gần khu vực quét.
- **Trang Nâng cao:** các module có tên, trạng thái và phần cấu hình riêng, ví dụ Phòng vệ chủ động, Tường lửa cá nhân, Safe Run, chống mã hóa tống tiền, giám sát truy cập và điện toán đám mây.
- **Nhật ký:** có khu vực riêng để xem hoạt động và sự kiện của các module, không dồn toàn bộ dữ liệu kỹ thuật vào trang chính.
- **Bản quyền/cập nhật:** tách thông tin khách hàng, thời hạn giấy phép, phiên bản engine/dữ liệu nhận diện và thao tác tìm bản mới.
- **Trợ giúp:** đường dẫn hỗ trợ được đặt ngay trong ứng dụng.

Nguồn giao diện và hướng dẫn hãng:
- [Bkav Pro – trang sản phẩm và ảnh giao diện](https://www.bkav.com/bkav-pro)
- [Bkav Pro Internet Security – ảnh các khu vực tính năng](https://www.bkav.com/bkav-pro-internet-security)
- [Hướng dẫn quét hiệu quả bằng Bkav Pro](https://www.bkav.com/ho-tro-khach-hang/-/view-content/135107/lam-the-nao-e-quet-virus-bang-bkav-pro-mot-cach-hieu-qua-)
- [Hướng dẫn quét sâu bằng Bkav Pro 2020](https://www.bkav.com/ho-tro-khach-hang/-/view-content/147380/quet-virus-sieu-a-hinh-bang-bkav-pro-2020-mot-cach-hieu-qua)

Giao diện RED SHIELD nên học **thứ bậc thông tin, cách phân nhóm, độ rõ trạng thái và luồng thao tác**; không sao chép logo, hình minh họa, câu chữ độc quyền hay nhận diện thương hiệu Bkav.

## 2. Nhóm chức năng Bkav Pro được công bố

Theo trang sản phẩm của Bkav, nhóm chức năng bao gồm:

| Nhóm | Ví dụ tính năng Bkav công bố |
|---|---|
| Quét và phát hiện | Quét nhanh, quét thông minh, quét sâu, quét bộ nhớ, quét file nén, quét theo lịch, phát hiện Rootkit, Trojan/Backdoor và mã độc đa hình |
| Phòng vệ chủ động | Realtime Protection, Proactive Protection/HIPS, nhận diện theo độ tín nhiệm, tự phòng vệ và phòng vệ cộng đồng |
| Mạng và web | Tường lửa cá nhân, Site Advisor, chặn web đen/Parental Control, Safe Facebook, bảo vệ ổ đĩa chia sẻ và ngăn chặn một số hình thức xâm nhập |
| Thiết bị và dữ liệu | USB Protection, bảo vệ Registry, Anti Ransomware, Anti Leak |
| Thực thi và giao dịch | Safe Run, Safe Payment, Safe Download, Anti Keylogger, bàn phím ảo |
| Vận hành và hỗ trợ | Cập nhật tự động, hoạt động nền, Nhật ký, Live Connect và hỗ trợ kỹ thuật 24/7 |

Danh sách trên là **tuyên bố tính năng từ nhà cung cấp**, không có nghĩa mọi phiên bản hoặc mọi gói đều có cùng cấu hình.

## 3. Đối chiếu RED SHIELD 3.8.0

| Năng lực | RED SHIELD hiện có | Khoảng trống so với nhóm tính năng Bkav |
|---|---|---|
| Quét nhanh/toàn bộ/tùy chọn | Có luồng quét qua Microsoft Defender | Cần lịch quét, cấu hình quét chi tiết và tiến trình nhất quán hơn |
| Office/Macro | Có kiểm tra cấu trúc gói Office và chuyển Microsoft Defender quét | Không phải engine phân tích hành vi VBA hay sandbox macro |
| Heuristic/AI file triage | Có chấm điểm heuristic cục bộ, giải thích tín hiệu và trợ lý AI tùy chọn | Không tương đương mạng reputation/cloud hoặc engine AV đa lớp |
| Bảo vệ thời gian thực | Microsoft Defender là engine bảo vệ của Windows; RED SHIELD đọc một số trạng thái và điều phối tác vụ | Chưa phải một engine realtime độc lập; cần màn hình trạng thái, cảnh báo và lịch sử rõ ràng hơn |
| Tường lửa | Có kiểm tra tư thế Windows Firewall và liên kết Windows Security | Chưa có module quản lý luật tường lửa riêng trong RED SHIELD |
| Ransomware | Có hiển thị một số trạng thái bảo vệ Windows; Controlled Folder Access chỉ là một lớp bảo vệ | Chưa có engine phát hiện hành vi mã hóa/khôi phục dữ liệu riêng |
| USB Protection | Chưa có module chính sách USB chuyên biệt | Cần phát hiện thiết bị, đề nghị quét bằng Defender và trạng thái rõ; không giả lập chặn USB |
| Safe Run/sandbox | Chưa có môi trường chạy cách ly thực sự | Cần nền tảng cô lập có ranh giới bảo mật thật, không phải chỉ mở tiến trình với nhãn “an toàn” |
| Web/Payment/Parental/Anti-keylogger | Chưa có các lớp bảo vệ trình duyệt, thanh toán, kiểm soát web hoặc chống ghi phím riêng | Cần extension, bộ lọc mạng hoặc cơ chế hệ điều hành chuyên biệt; không thể chỉ thêm nút bật/tắt |
| Nhật ký và cách ly | Có nhật ký quét, báo cáo và khu vực cách ly do người dùng xác nhận | Cần hợp nhất sự kiện theo module và bộ lọc/tìm kiếm tốt hơn |
| PC Center | Có kiểm tra sức khỏe PC, thống kê ứng dụng tiền cảnh và dọn cache có xem trước | Đây là phần mở rộng riêng của RED SHIELD, không phải đối thủ trực tiếp của engine AV |
| Giấy phép/cập nhật | Có giấy phép offline và kiểm tra/cập nhật bản phát hành | Cần làm rõ trạng thái dữ liệu nhận diện Defender riêng với phiên bản ứng dụng RED SHIELD |

**Giới hạn quan trọng:** Microsoft Defender tiếp tục là engine quét và xử lý mã độc. Không được mô tả các module RED SHIELD chưa có như thể chúng đã hoạt động; cũng không được tuyên bố RED SHIELD có Safe Run, tường lửa riêng hay bảo vệ giao dịch nếu chỉ đang mở trang cài đặt Windows.

## 4. Lộ trình nên ưu tiên

### P0 – Hoàn thiện giao diện và hiệu ứng
- Chuẩn hóa lưới, khoảng cách, kích thước cửa sổ, DPI, cuộn và trạng thái disabled cho tất cả trang.
- Hoàn thiện hover, pressed, focus, loading, empty, error và success states; mọi nút phải có hành động thật.
- Thêm chuyển trang nhẹ, tiến trình quét mượt, trạng thái hoạt động có chuyển động tiết chế; không dùng animation gây nhiễu hoặc làm chậm máy.
- Đưa phần Nâng cao thành danh mục module có trạng thái thực tế, mô tả rõ module do RED SHIELD hay Windows cung cấp.
- Thêm trang Giới thiệu thể hiện tác giả, phiên bản ứng dụng, phiên bản engine Defender và thông tin cập nhật.

### P1 – Tích hợp Defender thành một trung tâm bảo vệ dễ hiểu
- Hiển thị riêng trạng thái Real-time Protection, Tamper Protection, Firewall, Security Intelligence và thời điểm cập nhật.
- Hiển thị sự kiện phát hiện gần đây, lịch sử hành động và đường dẫn đến Protection History.
- Xây dựng lịch quét có xác nhận, hiển thị lịch đã đăng ký và cho phép hủy lịch.
- Hợp nhất Nhật ký, cách ly và báo cáo theo bộ lọc: loại tác vụ, thời gian, kết quả và nguồn phát hiện.

### P2 – Bảo vệ thiết bị và ransomware dựa trên Windows
- Theo dõi sự kiện thiết bị USB và cung cấp thao tác quét thiết bị bằng Defender.
- Hiển thị trạng thái Controlled Folder Access và các cảnh báo liên quan nếu Windows cung cấp dữ liệu.
- Không tự ý thay đổi chính sách Defender, Firewall hay quyền truy cập thiết bị nếu người dùng chưa xác nhận; có hướng dẫn khôi phục cấu hình.

### P3 – Cô lập thực thi và bảo vệ web
- Chỉ phát triển Safe Run khi có thể sử dụng một sandbox/VM hoặc ranh giới cô lập được Windows hỗ trợ và có thể kiểm chứng.
- Chỉ phát triển bảo vệ web/thanh toán khi có kiến trúc lọc mạng hoặc extension trình duyệt thực sự, cập nhật được và có chính sách quyền riêng tư rõ ràng.

## 5. Tiêu chí thiết kế chuyển động

Ảnh chụp giao diện công khai của Bkav cho phép đánh giá bố cục và phân cấp, nhưng không đủ để kết luận chính xác easing, thời lượng hay mọi animation nội bộ của Bkav. RED SHIELD nên dùng một motion system riêng:

- Hover/pressed/focus: phản hồi ngắn, có thể nhận biết bằng chuột và bàn phím.
- Chuyển trang: fade/slide nhẹ, không khóa thao tác.
- Quét: vòng trạng thái và progress animation chỉ chạy khi tác vụ đang thực sự hoạt động; dừng ngay khi hoàn tất/hủy.
- Trạng thái nguy hiểm: màu sắc, biểu tượng và văn bản cùng thể hiện, không chỉ dựa vào màu.
- Tôn trọng giảm chuyển động, DPI scaling và cấu hình máy yếu.

## 6. Nguyên tắc thực hiện

1. Mỗi tính năng phải có nguồn dữ liệu, hành động thật, quyền cần thiết, trạng thái lỗi và cách kiểm thử.
2. Phân biệt rõ tính năng của RED SHIELD với chức năng do Microsoft Defender/Windows cung cấp.
3. Không tạo toggle giả, điểm bảo mật giả, cảnh báo giả hoặc tuyên bố “đã bảo vệ” khi chỉ đọc trạng thái.
4. Ưu tiên tính đúng và khả năng kiểm chứng trước số lượng mục trên menu.
5. Giao diện RED SHIELD giữ nhận diện riêng: tên, logo, màu đỏ, biểu tượng và nội dung riêng; tham khảo cấu trúc công khai của Bkav chứ không sao chép tài sản thương hiệu.

