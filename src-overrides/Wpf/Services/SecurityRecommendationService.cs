namespace RedShield.Desktop.Services;

public sealed record SecurityRecommendation(
    string Severity,
    string Title,
    string Finding,
    string Recommendation)
{
    public string DisplayText => $"[{Severity}] {Title}{Environment.NewLine}{Finding}{Environment.NewLine}Đề xuất: {Recommendation}";
}

/// <summary>
/// Produces read-only posture guidance from observed Windows security state.
/// Recommendations never change local policy automatically.
/// </summary>
public sealed class SecurityRecommendationService
{
    public IReadOnlyList<SecurityRecommendation> Evaluate(
        SecurityHealthSnapshot snapshot,
        IReadOnlyList<DefenderThreatDetection> detections)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        detections ??= Array.Empty<DefenderThreatDetection>();

        var results = new List<SecurityRecommendation>();
        if (!snapshot.DefenderAvailable || !snapshot.DefenderActive)
        {
            results.Add(new("Cao", "Microsoft Defender không bảo vệ chủ động",
                "Trạng thái cho thấy Defender không hoạt động hoặc không phải antivirus chính.",
                "Mở Windows Security > Virus & threat protection để xác định sản phẩm bảo vệ đang được sử dụng."));
        }
        if (snapshot.RealTimeProtectionEnabled == false)
        {
            results.Add(new("Cao", "Bảo vệ thời gian thực đang tắt",
                "Defender báo RealTimeProtectionEnabled = False.",
                "Kiểm tra Virus & threat protection settings; nếu thiết bị do tổ chức quản lý, liên hệ quản trị viên."));
        }
        else if (snapshot.RealTimeProtectionEnabled is null)
        {
            results.Add(new("Thông tin", "Chưa xác minh được bảo vệ thời gian thực",
                "Windows không trả về trạng thái rõ ràng; RED SHIELD không coi trạng thái này là bật.",
                "Mở Windows Security để xác minh trực tiếp."));
        }

        if (snapshot.FirewallEnabled == false)
        {
            var disabled = snapshot.FirewallProfiles.Where(x => x.Enabled == false).Select(x => x.Name).ToArray();
            results.Add(new("Cao", "Có hồ sơ Windows Firewall đang tắt",
                "Hồ sơ: " + (disabled.Length == 0 ? "không xác định" : string.Join(", ", disabled)) + ".",
                "Kiểm tra Domain, Private và Public network trong Windows Security > Firewall & network protection."));
        }
        else if (snapshot.FirewallEnabled is null)
        {
            results.Add(new("Thông tin", "Chưa xác minh được Windows Firewall",
                "Không đọc được trạng thái của các hồ sơ tường lửa.",
                "Mở Firewall & network protection để kiểm tra các hồ sơ mạng."));
        }

        if (snapshot.SignatureLastUpdatedUtc is { } signatureDate &&
            DateTimeOffset.UtcNow - signatureDate > TimeSpan.FromDays(7))
        {
            results.Add(new("Trung bình", "Dữ liệu nhận diện đã cũ",
                $"Lần cập nhật được báo cáo: {signatureDate.ToLocalTime():dd/MM/yyyy HH:mm}.",
                "Yêu cầu cập nhật security intelligence trong Windows Security hoặc từ trang Bảo mật Windows của RED SHIELD."));
        }
        else if (snapshot.SignatureLastUpdatedUtc is null)
        {
            results.Add(new("Thông tin", "Không xác định thời điểm cập nhật dữ liệu nhận diện",
                "Không có timestamp hợp lệ từ Microsoft Defender.",
                "Kiểm tra Protection updates trong Windows Security."));
        }

        if (snapshot.TamperProtectionEnabled == false)
        {
            results.Add(new("Trung bình", "Tamper Protection đang tắt",
                "Defender báo cơ chế chống thay đổi trái phép đang tắt.",
                "Đánh giá thiết lập này trong Windows Security; không thay đổi trên thiết bị do tổ chức quản lý nếu chưa được phép."));
        }
        if (snapshot.ControlledFolderAccessMode == 0)
        {
            results.Add(new("Trung bình", "Controlled Folder Access đang tắt",
                "Lớp bảo vệ thư mục được kiểm soát hiện không bật.",
                "Đánh giá nhu cầu bảo vệ thư mục và ứng dụng tương thích trong Windows Security > Ransomware protection."));
        }
        else if (snapshot.ControlledFolderAccessMode is null)
        {
            results.Add(new("Thông tin", "Chưa xác minh được Controlled Folder Access",
                "Windows không trả về trạng thái rõ ràng.",
                "Kiểm tra Ransomware protection trong Windows Security."));
        }

        if (snapshot.QuickScanAge is > 7)
        {
            results.Add(new("Thông tin", "Lần quét nhanh gần nhất đã lâu",
                $"Windows báo QuickScanAge = {snapshot.QuickScanAge} ngày.",
                "Chạy quét nhanh bằng Microsoft Defender."));
        }
        if (snapshot.FullScanAge is > 30)
        {
            results.Add(new("Thông tin", "Lần quét toàn bộ gần nhất đã lâu",
                $"Windows báo FullScanAge = {snapshot.FullScanAge} ngày.",
                "Cân nhắc quét toàn bộ khi thiết bị không cần sử dụng tác vụ nặng."));
        }

        foreach (var detection in detections.Where(x => x.IsActive == true))
        {
            results.Add(new("Nghiêm trọng", "Defender báo mối đe dọa còn hoạt động",
                $"{detection.ThreatName} · Threat ID {detection.ThreatId}.",
                "Mở Protection History trong Windows Security, xem trạng thái xử lý và làm theo hướng dẫn của Defender. Không tự khôi phục tệp liên quan."));
        }
        foreach (var detection in detections.Where(x => x.IsActive == false && x.ActionSuccess == false))
        {
            results.Add(new("Cao", "Cần xác minh hành động xử lý của Defender",
                $"{detection.ThreatName} · Defender không xác nhận hành động thành công.",
                "Kiểm tra Protection History, cập nhật security intelligence và chạy lại quét theo khuyến nghị của Windows."));
        }

        if (results.Count == 0)
        {
            results.Add(new("Tốt", "Không phát hiện vấn đề trong các mục đã đọc",
                "Các chỉ số Defender và Firewall được đọc không tạo ra cảnh báo theo quy tắc hiện tại.",
                "Duy trì cập nhật bảo vệ và kiểm tra Windows Security định kỳ. Điều này không phải chứng nhận thiết bị sạch tuyệt đối."));
        }

        var order = new Dictionary<string, int>(StringComparer.Ordinal)
        {
            ["Nghiêm trọng"] = 0, ["Cao"] = 1, ["Trung bình"] = 2, ["Thông tin"] = 3, ["Tốt"] = 4
        };
        return results.OrderBy(x => order.TryGetValue(x.Severity, out var rank) ? rank : 5)
            .ThenBy(x => x.Title, StringComparer.Ordinal)
            .ToArray();
    }
}
