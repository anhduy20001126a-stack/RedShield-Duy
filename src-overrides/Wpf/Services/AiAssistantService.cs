using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace RedShield.Desktop.Services;

public sealed record AiAssistantReply(string Answer, bool UsedCloudModel, string ModeLabel);

public sealed class AiAssistantService
{
    private static readonly HttpClient Http = new()
    {
        Timeout = TimeSpan.FromSeconds(45)
    };

    private readonly string _settingsPath = Path.Combine(
        Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
        "RedShield", "AI", "provider.json");

    private sealed record StoredProviderSettings(string Endpoint, string Model, string ProtectedApiKey);

    public (string Endpoint, string Model, bool HasApiKey) GetConnectionSummary()
    {
        var settings = ReadSettings();
        return (
            settings.Endpoint,
            settings.Model,
            !string.IsNullOrWhiteSpace(settings.ApiKey));
    }

    public void SaveProviderSettings(string endpoint, string model, string apiKey)
    {
        endpoint = (endpoint ?? "").Trim();
        model = (model ?? "").Trim();
        apiKey = (apiKey ?? "").Trim();

        if (string.IsNullOrWhiteSpace(endpoint))
            throw new ArgumentException("Hãy nhập endpoint HTTPS tương thích OpenAI.");
        if (!Uri.TryCreate(endpoint, UriKind.Absolute, out var uri) ||
            (uri.Scheme != Uri.UriSchemeHttps &&
             !(uri.Scheme == Uri.UriSchemeHttp && (uri.Host.Equals("localhost", StringComparison.OrdinalIgnoreCase) || uri.Host == "127.0.0.1"))))
            throw new ArgumentException("Endpoint phải dùng HTTPS. HTTP chỉ được chấp nhận cho localhost.");
        if (string.IsNullOrWhiteSpace(model))
            throw new ArgumentException("Hãy nhập tên model.");
        if (apiKey.Length > 4096)
            throw new ArgumentException("API key vượt quá độ dài cho phép.");

        var protectedKey = Convert.ToBase64String(
            ProtectedData.Protect(Encoding.UTF8.GetBytes(apiKey), null, DataProtectionScope.CurrentUser));

        var directory = Path.GetDirectoryName(_settingsPath)!;
        Directory.CreateDirectory(directory);
        var temp = _settingsPath + ".tmp";
        var json = JsonSerializer.Serialize(new StoredProviderSettings(endpoint, model, protectedKey));
        File.WriteAllText(temp, json, new UTF8Encoding(false));
        if (File.Exists(_settingsPath)) File.Replace(temp, _settingsPath, null);
        else File.Move(temp, _settingsPath);
    }

    public void ClearProviderSettings()
    {
        try { if (File.Exists(_settingsPath)) File.Delete(_settingsPath); }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    public async Task<AiAssistantReply> AskAsync(
        string question,
        string securityContext,
        bool useCloudModel,
        CancellationToken cancellationToken = default)
    {
        question = (question ?? "").Trim();
        if (question.Length == 0)
            throw new ArgumentException("Hãy nhập câu hỏi cho AI Security Assistant.");
        if (question.Length > 2000)
            throw new ArgumentException("Câu hỏi dài hơn giới hạn 2.000 ký tự.");

        var settings = ReadSettings();
        if (useCloudModel && !string.IsNullOrWhiteSpace(settings.ApiKey))
        {
            var answer = await AskCloudAsync(
                settings.Endpoint, settings.Model, settings.ApiKey, question,
                LimitContext(securityContext), cancellationToken);
            return new AiAssistantReply(answer, true, "Mô hình AI trực tuyến");
        }

        return new AiAssistantReply(
            BuildLocalAnswer(question, LimitContext(securityContext)),
            false,
            "Trợ lý cục bộ");
    }

    private async Task<string> AskCloudAsync(
        string endpoint,
        string model,
        string apiKey,
        string question,
        string context,
        CancellationToken cancellationToken)
    {
        var uri = NormalizeEndpoint(endpoint);
        var payload = new
        {
            model,
            temperature = 0.2,
            max_tokens = 650,
            messages = new object[]
            {
                new
                {
                    role = "system",
                    content = "Bạn là RED SHIELD AI Security Assistant. Trả lời bằng tiếng Việt, rõ ràng, thận trọng và chỉ dựa trên ngữ cảnh được cung cấp. Phân biệt dữ kiện, dấu hiệu nghi ngờ và kết luận đã xác minh. Không được khẳng định tệp là virus chỉ từ heuristic. Không yêu cầu người dùng tắt antivirus, firewall hoặc Tamper Protection. Không tự ý đề xuất xóa tệp hệ thống. Không giả vờ đã quét hoặc xử lý thiết bị. Bạn không có quyền thực thi lệnh hay điều khiển máy tính."
                },
                new
                {
                    role = "user",
                    content = "Ngữ cảnh bảo mật đã được RED SHIELD thu thập (chỉ metadata, không có nội dung tệp):\n" +
                              context + "\n\nCâu hỏi: " + question
                }
            }
        };

        using var request = new HttpRequestMessage(HttpMethod.Post, uri);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", apiKey);
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        request.Content = new StringContent(JsonSerializer.Serialize(payload), Encoding.UTF8, "application/json");

        using var response = await Http.SendAsync(request, HttpCompletionOption.ResponseHeadersRead, cancellationToken);
        var body = await response.Content.ReadAsStringAsync(cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            var detail = body.Length > 600 ? body[..600] : body;
            throw new HttpRequestException(
                $"Nhà cung cấp AI trả HTTP {(int)response.StatusCode}: {detail}",
                null, response.StatusCode);
        }

        using var document = JsonDocument.Parse(body);
        if (!document.RootElement.TryGetProperty("choices", out var choices) ||
            choices.ValueKind != JsonValueKind.Array || choices.GetArrayLength() == 0)
            throw new InvalidDataException("Phản hồi AI không có choices hợp lệ.");

        var choice = choices[0];
        if (!choice.TryGetProperty("message", out var message) ||
            !message.TryGetProperty("content", out var content))
            throw new InvalidDataException("Phản hồi AI không có nội dung message.");

        var answer = content.ValueKind == JsonValueKind.String ? content.GetString() : null;
        if (string.IsNullOrWhiteSpace(answer))
            throw new InvalidDataException("Mô hình AI trả lời rỗng.");
        return answer.Trim();
    }

    private static Uri NormalizeEndpoint(string endpoint)
    {
        if (!Uri.TryCreate(endpoint, UriKind.Absolute, out var baseUri))
            throw new ArgumentException("Endpoint AI không hợp lệ.");
        var path = baseUri.AbsolutePath.TrimEnd('/');
        if (path.EndsWith("/chat/completions", StringComparison.OrdinalIgnoreCase))
            return baseUri;
        var suffix = path.EndsWith("/v1", StringComparison.OrdinalIgnoreCase)
            ? "/chat/completions"
            : "/v1/chat/completions";
        var builder = new UriBuilder(baseUri) { Path = path + suffix };
        return builder.Uri;
    }

    private (string Endpoint, string Model, string ApiKey) ReadSettings()
    {
        try
        {
            if (!File.Exists(_settingsPath))
                return ("https://api.openai.com/v1/chat/completions", "gpt-4o-mini", "");
            var stored = JsonSerializer.Deserialize<StoredProviderSettings>(File.ReadAllText(_settingsPath));
            if (stored is null) return ("https://api.openai.com/v1/chat/completions", "gpt-4o-mini", "");
            var protectedBytes = Convert.FromBase64String(stored.ProtectedApiKey);
            var clearBytes = ProtectedData.Unprotect(protectedBytes, null, DataProtectionScope.CurrentUser);
            var key = Encoding.UTF8.GetString(clearBytes);
            CryptographicOperations.ZeroMemory(clearBytes);
            return (stored.Endpoint, stored.Model, key);
        }
        catch (Exception ex) when (ex is IOException or JsonException or FormatException or
            CryptographicException or UnauthorizedAccessException)
        {
            return ("https://api.openai.com/v1/chat/completions", "gpt-4o-mini", "");
        }
    }

    private static string LimitContext(string? context)
    {
        var safe = string.IsNullOrWhiteSpace(context) ? "Chưa có dữ liệu bảo mật được tải." : context.Trim();
        return safe.Length > 5000 ? safe[..5000] : safe;
    }

    private static string BuildLocalAnswer(string question, string context)
    {
        var lower = question.ToLowerInvariant();
        if (lower.Contains("điểm") || lower.Contains("an toàn") || lower.Contains("bảo mật"))
        {
            return "Đây là tư vấn cục bộ dựa trên dữ liệu đang hiển thị trong RED SHIELD.\n\n" +
                   context + "\n\nĐiểm số là chỉ báo tư thế bảo mật, không phải xác suất máy tính nhiễm virus. " +
                   "Hãy xử lý các cảnh báo cấu hình trước và chạy Microsoft Defender để kiểm tra tệp nghi ngờ.";
        }

        if (lower.Contains("virus") || lower.Contains("mã độc") || lower.Contains("malware") ||
            lower.Contains("quét") || lower.Contains("diệt"))
        {
            return "RED SHIELD kết hợp phân tích dấu hiệu tĩnh với Microsoft Defender. AI Risk Engine chỉ xếp hạng tín hiệu đáng ngờ; " +
                   "nó không xác nhận một tệp là virus. Hãy chọn tệp trong tab Phân tích tệp, chạy quét Defender ở chế độ không tự xử lý, " +
                   "sau đó đọc kết quả trước khi quyết định cách ly.\n\nNgữ cảnh hiện tại:\n" + context;
        }

        if (lower.Contains("file") || lower.Contains("tệp") || lower.Contains("chương trình"))
        {
            return "Để đánh giá một tệp, hãy dùng tab Phân tích tệp. RED SHIELD tính SHA-256, kiểm tra cấu trúc PE, chữ ký Authenticode, " +
                   "entropy mẫu, vị trí lưu trữ và một số chỉ báo script thường bị lạm dụng. Các dấu hiệu này là heuristic, " +
                   "không thay thế quét antivirus.\n\n" + context;
        }

        return "Tôi đang chạy ở chế độ trợ lý cục bộ. Tôi có thể giải thích điểm bảo mật, dấu hiệu tệp đáng ngờ và quy trình kiểm tra an toàn. " +
               "Để có câu trả lời ngôn ngữ tự nhiên chuyên sâu hơn, hãy cấu hình nhà cung cấp AI tương thích OpenAI và bật gửi câu hỏi trực tuyến. " +
               "Chỉ metadata bảo mật đã rút gọn được gửi; RED SHIELD không gửi nội dung tệp.\n\n" + context;
    }
}
