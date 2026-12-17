$ErrorActionPreference = 'Stop'
$Version = '4.4.0'

function Find-CSharpBlockEnd([string]$Text, [int]$OpenBrace) {
    $depth = 0
    $state = 'code'
    for ($i = $OpenBrace; $i -lt $Text.Length; $i++) {
        $ch = $Text[$i]
        $next = if ($i + 1 -lt $Text.Length) { $Text[$i + 1] } else { [char]0 }
        if ($state -eq 'string') { if ($ch -eq '\') { $i++; continue }; if ($ch -eq '"') { $state = 'code' }; continue }
        if ($state -eq 'char') { if ($ch -eq '\') { $i++; continue }; if ($ch -eq "'") { $state = 'code' }; continue }
        if ($state -eq 'line-comment') { if ($ch -eq [char]10) { $state = 'code' }; continue }
        if ($state -eq 'block-comment') { if ($ch -eq '*' -and $next -eq '/') { $state = 'code'; $i++ }; continue }
        if ($ch -eq '/' -and $next -eq '/') { $state = 'line-comment'; $i++; continue }
        if ($ch -eq '/' -and $next -eq '*') { $state = 'block-comment'; $i++; continue }
        if ($ch -eq '"') { $state = 'string'; continue }
        if ($ch -eq "'") { $state = 'char'; continue }
        if ($ch -eq '{') { $depth++ }
        if ($ch -eq '}') { $depth--; if ($depth -eq 0) { return $i } }
    }
    throw 'Không tìm thấy dấu đóng khối C# tương ứng.'
}
function Remove-CSharpMethod([string]$Text, [string]$Signature) {
    $at = $Text.IndexOf($Signature, [StringComparison]::Ordinal)
    if ($at -lt 0) { return $Text }
    $open = $Text.IndexOf('{', $at + $Signature.Length)
    if ($open -lt 0) { throw "Không tìm thấy thân phương thức: $Signature" }
    $close = Find-CSharpBlockEnd $Text $open
    $lineStart = $Text.LastIndexOf([char]10, $at)
    $lineStart = if ($lineStart -lt 0) { 0 } else { $lineStart + 1 }
    $end = $close + 1
    while ($end -lt $Text.Length -and ($Text[$end] -eq [char]13 -or $Text[$end] -eq [char]10)) { $end++ }
    return $Text.Substring(0, $lineStart) + $Text.Substring($end)
}
function Replace-Required([string]$Text, [string]$Old, [string]$New, [string]$Label) {
    if (-not $Text.Contains($Old)) { throw "Không tìm thấy điểm chèn bắt buộc: $Label" }
    return $Text.Replace($Old, $New)
}

$batchPath = '.\OfficeEngine\engine\office_batch.go'
$batch = Get-Content -Raw $batchPath
$nl = [Environment]::NewLine
$tab = [string][char]9
$importPattern = '(?s)import\s*\(\s*"fmt"\s*"os"\s*"path/filepath"\s*"strings"\s*\)'
$newImports = 'import (' + $nl + $tab + '"crypto/sha256"' + $nl + $tab + '"fmt"' + $nl + $tab + '"io"' + $nl + $tab + '"os"' + $nl + $tab + '"path/filepath"' + $nl + $tab + '"strings"' + $nl + ')'
if (-not [regex]::IsMatch($batch, $importPattern)) { throw 'Không khớp khối import Office Engine.' }
$batch = [regex]::Replace($batch, $importPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $newImports })
$summaryPattern = '(?m)(\s*Warnings\s+int)\r?\n\s*}'
if (-not [regex]::IsMatch($batch, $summaryPattern)) { throw 'Không khớp bộ đếm tổng kết Office.' }
$batch = [regex]::Replace($batch, $summaryPattern, '$1' + $nl + $tab + 'OriginalsDeleted   int' + $nl + $tab + 'OriginalsKept      int' + $nl + '}')
$batch = $batch.Replace('item.NeedsClean = inspection.HasVBA || inspection.HasActiveX || inspection.HasCustomUI',
    'item.NeedsClean = inspection.HasVBA || inspection.HasXLMMacro || inspection.HasActiveX || inspection.HasCustomUI || inspection.HasOLE')
$goTail = @'
// hashRegularOfficeFile hashes a regular, non-symlink file. The file identity
// and SHA-256 are checked again before deletion so changed/replaced sources stay.
func hashRegularOfficeFile(path string) ([32]byte, os.FileInfo, error) {
	var zero [32]byte
	linkInfo, err := os.Lstat(path)
	if err != nil { return zero, nil, err }
	if linkInfo.Mode()&os.ModeSymlink != 0 || !linkInfo.Mode().IsRegular() {
		return zero, nil, fmt.Errorf("đường dẫn nguồn không phải tệp thường hoặc là liên kết tượng trưng")
	}
	f, err := os.Open(path)
	if err != nil { return zero, nil, err }
	defer f.Close()
	openedInfo, err := f.Stat()
	if err != nil { return zero, nil, err }
	if !os.SameFile(linkInfo, openedInfo) { return zero, nil, fmt.Errorf("tệp nguồn đã thay đổi trong lúc mở") }
	h := sha256.New()
	if _, err := io.Copy(h, f); err != nil { return zero, nil, err }
	var sum [32]byte
	copy(sum[:], h.Sum(nil))
	return sum, openedInfo, nil
}

func verifiedMacroFreeOutput(path string) error {
	info, err := os.Lstat(path)
	if err != nil { return fmt.Errorf("không tìm thấy bản sạch: %w", err) }
	if info.Mode()&os.ModeSymlink != 0 || !info.Mode().IsRegular() || info.Size() == 0 {
		return fmt.Errorf("bản sạch không phải tệp thường hợp lệ")
	}
	inspection, err := InspectOfficeFile(path)
	if err != nil { return fmt.Errorf("không đọc lại được bản sạch: %w", err) }
	if inspection.HasVBA || inspection.HasXLMMacro || inspection.HasActiveX || inspection.HasOLE || inspection.HasCustomUI || inspection.HasSignature {
		return fmt.Errorf("bản sạch vẫn còn thành phần macro, OLE hoặc chữ ký chưa được loại bỏ")
	}
	return nil
}

// BatchCleanOfficeItems creates and verifies a clean copy before attempting to
// remove the source. XLM, embedded OLE, XLSB, failures and changed sources are
// intentionally left untouched.
func BatchCleanOfficeItems(items []OfficeScanItem, progress func(string)) ([]OfficeScanItem, OfficeBatchCleanSummary) {
	var summary OfficeBatchCleanSummary
	updated := make([]OfficeScanItem, len(items))
	copy(updated, items)
	for i := range updated {
		item := &updated[i]
		if item.Err != "" || !item.NeedsClean { continue }
		summary.Candidates++
		if item.Inspection.HasXLMMacro {
			item.Outcome = "skipped-xlm"
			item.Err = "Có macro Excel 4.0 (XLM); chưa thể loại bỏ an toàn. Tệp gốc được giữ nguyên."
			summary.SkippedXLM++
			summary.OriginalsKept++
			if progress != nil { progress("BỎ QUA XLM — GIỮ NGUYÊN TỆP GỐC: " + item.Path) }
			continue
		}
		if item.Inspection.HasOLE {
			item.Outcome = "skipped-ole"
			item.Err = "Có đối tượng OLE nhúng có thể chứa macro chưa nhận diện; tệp gốc được giữ nguyên."
			summary.SkippedOLE++
			summary.OriginalsKept++
			if progress != nil { progress("BỎ QUA OLE — GIỮ NGUYÊN TỆP GỐC: " + item.Path) }
			continue
		}
		if strings.EqualFold(item.Extension, ".xlsb") {
			item.Outcome = "skipped-xlsb"
			item.Err = "XLSB là định dạng nhị phân chưa hỗ trợ làm sạch an toàn; tệp gốc được giữ nguyên."
			summary.SkippedUnsupported++
			summary.OriginalsKept++
			if progress != nil { progress("BỎ QUA XLSB — GIỮ NGUYÊN TỆP GỐC: " + item.Path) }
			continue
		}
		if progress != nil { progress("Đang tạo và xác minh bản sạch: " + item.Path) }
		originalHash, originalInfo, err := hashRegularOfficeFile(item.Path)
		if err != nil {
			item.Outcome = "failed"
			item.Err = "Không thể xác minh tệp gốc trước khi xử lý: " + err.Error()
			summary.Failed++
			summary.OriginalsKept++
			if progress != nil { progress("KHÔNG XÓA TỆP GỐC: " + item.Path + " — " + item.Err) }
			continue
		}
		output, before, err := CleanOfficeCopy(item.Path)
		if err != nil {
			item.Outcome = "failed"
			item.Err = err.Error()
			summary.Failed++
			summary.OriginalsKept++
			if progress != nil { progress("TẠO BẢN SẠCH THẤT BẠI — GIỮ NGUYÊN TỆP GỐC: " + item.Path + " — " + err.Error()) }
			continue
		}
		item.OutputPath = output
		item.Inspection = before
		if err = verifiedMacroFreeOutput(output); err != nil {
			item.Outcome = "cleaned-original-kept"
			item.Err = "Đã tạo bản sao nhưng xác minh bổ sung không đạt; tệp gốc được giữ nguyên: " + err.Error()
			summary.Failed++
			summary.OriginalsKept++
			if progress != nil { progress("KHÔNG XÓA TỆP GỐC: " + item.Path + " — " + err.Error()) }
			continue
		}
		summary.Cleaned++
		currentHash, currentInfo, hashErr := hashRegularOfficeFile(item.Path)
		if hashErr != nil || !os.SameFile(originalInfo, currentInfo) || originalHash != currentHash {
			item.Outcome = "cleaned-original-kept"
			item.Err = "Tệp gốc đã thay đổi hoặc không thể xác minh sau khi tạo bản sạch; giữ nguyên tệp gốc."
			summary.OriginalsKept++
			if progress != nil { progress("TỆP GỐC ĐÃ THAY ĐỔI — GIỮ NGUYÊN CẢ HAI BẢN: " + item.Path) }
			continue
		}
		if err = os.Remove(item.Path); err != nil {
			item.Outcome = "cleaned-original-kept"
			item.Err = "Đã tạo bản sạch nhưng Windows không cho phép xóa tệp gốc; giữ lại cả hai bản: " + err.Error()
			summary.OriginalsKept++
			if progress != nil { progress("ĐÃ TẠO BẢN SẠCH, KHÔNG XÓA ĐƯỢC TỆP GỐC: " + item.Path) }
			continue
		}
		item.Outcome = "cleaned-original-deleted"
		summary.OriginalsDeleted++
		if progress != nil { progress("ĐÃ XÁC MINH BẢN SẠCH VÀ XÓA TỆP GỐC: " + output) }
	}
	return updated, summary
}
'@
$batchMarker = '// BatchCleanOfficeItems creates verified no-VBA copies for supported files.'
$batchIndex = $batch.IndexOf($batchMarker, [StringComparison]::Ordinal)
if ($batchIndex -lt 0) { throw 'Không tìm thấy BatchCleanOfficeItems để thay thế.' }
$batch = $batch.Substring(0, $batchIndex) + $goTail
Set-Content -Path $batchPath -Value $batch -Encoding utf8

# Align the existing engine tests with the new source-replacement contract.
$batchTestsPath = '.\OfficeEngine\engine\office_batch_test.go'
$batchTests = Get-Content -Raw $batchTestsPath
$batchTestFunctionMarker = 'func TestBatchCleanOfficeItemsCreatesCopiesAndSkipsXLM(t *testing.T) {'
$batchTestFunctionStart = $batchTests.IndexOf($batchTestFunctionMarker, [StringComparison]::Ordinal)
if ($batchTestFunctionStart -lt 0) { throw 'Không tìm thấy test batch làm sạch Office.' }
$fixtureLine = 'macroFile := makeOfficeFixture(t, ".docm", true)'
$fixtureAt = $batchTests.IndexOf($fixtureLine, $batchTestFunctionStart, [StringComparison]::Ordinal)
if ($fixtureAt -lt 0) { throw 'Không tìm thấy fixture macro trong test batch.' }
$fixtureEnd = $fixtureAt + $fixtureLine.Length
$newline = if ($batchTests.Contains(([string][char]13 + [char]10))) { ([string][char]13 + [char]10) } else { [string][char]10 }
$batchTests = $batchTests.Insert($fixtureEnd, $newline + [string][char]9 + 'xlmFile := makeOfficeFixture(t, ".docm", true)')
$batchTests = Replace-Required $batchTests 'Path: macroFile, Extension: ".docm", Inspection: OfficeInspection{HasVBA: true, HasXLMMacro: true}' 'Path: xlmFile, Extension: ".docm", Inspection: OfficeInspection{HasVBA: true, HasXLMMacro: true}' 'independent XLM source'
$batchTests = Replace-Required $batchTests 'updated[0].Outcome != "cleaned"' 'updated[0].Outcome != "cleaned-original-deleted"' 'successful source deletion outcome'
$oldOriginalCheck = @'
	if _, err := os.Stat(macroFile); err != nil {
		t.Fatalf("original document was altered or removed: %v", err)
	}
'@
$newOriginalCheck = @'
	if _, err := os.Stat(macroFile); !os.IsNotExist(err) {
		t.Fatalf("original source should be removed only after a verified clean copy: %v", err)
	}
	if _, err := os.Stat(xlmFile); err != nil {
		t.Fatalf("XLM source must remain untouched: %v", err)
	}
	if summary.OriginalsDeleted != 1 || summary.OriginalsKept != 1 {
		t.Fatalf("unexpected source deletion counters: %+v", summary)
	}
'@
$batchOriginalPattern = '(?s)if _, err := os\.Stat\(macroFile\); err != nil \{\s*t\.Fatalf\("original document was altered or removed: %v", err\)\s*\}'
if ($batchTests -notmatch $batchOriginalPattern) { throw 'Không tìm thấy assertion giữ tệp gốc cũ trong engine test.' }
$batchTests = [regex]::Replace($batchTests, $batchOriginalPattern, $newOriginalCheck)
$batchTests = $batchTests.Replace('if check.HasVBA || check.HasActiveX || check.HasCustomUI {', 'if check.HasVBA || check.HasXLMMacro || check.HasActiveX || check.HasOLE || check.HasCustomUI || check.HasSignature {')
$batchTests = $batchTests.Replace('Inspection: OfficeInspection{HasOLE: true}, NeedsClean: false', 'Inspection: OfficeInspection{HasOLE: true}, NeedsClean: true')
$batchTestMarker = 'func TestExpandWindowsFileDialogParts(t *testing.T) {'
$extraBatchTests = @'
func TestBatchCleanFailureKeepsOriginal(t *testing.T) {
	path := filepath.Join(t.TempDir(), "broken.docm")
	if err := os.WriteFile(path, []byte("not a valid Office ZIP"), 0600); err != nil { t.Fatal(err) }
	items := []OfficeScanItem{{Path: path, Extension: ".docm", Inspection: OfficeInspection{HasVBA: true}, NeedsClean: true}}
	updated, summary := BatchCleanOfficeItems(items, nil)
	if summary.Failed != 1 || summary.OriginalsDeleted != 0 || summary.OriginalsKept != 1 {
		t.Fatalf("failure must leave the original in place: %+v", summary)
	}
	if updated[0].Outcome != "failed" { t.Fatalf("unexpected failure outcome: %+v", updated[0]) }
	if _, err := os.Stat(path); err != nil { t.Fatalf("failed cleanup removed the source: %v", err) }
}

'@
$batchTests = Replace-Required $batchTests $batchTestMarker ($extraBatchTests + $batchTestMarker) 'failure retention test'
Set-Content -Path $batchTestsPath -Value $batchTests -Encoding utf8

$cliTestsPath = '.\OfficeEngine\cmd\redshield-office\main_test.go'
$cliTests = Get-Content -Raw $cliTestsPath
$cliTests = Replace-Required $cliTests 'updated[0].Outcome != "cleaned"' 'updated[0].Outcome != "cleaned-original-deleted"' 'CLI source deletion outcome'
$oldCliOriginalCheck = @'
	if _, err := os.Stat(macroFile); err != nil {
		t.Fatalf("original file was changed: %v", err)
	}
'@
$newCliOriginalCheck = @'
	if _, err := os.Stat(macroFile); !os.IsNotExist(err) {
		t.Fatalf("original source should be removed after the verified clean copy: %v", err)
	}
	if cleanSummary.OriginalsDeleted != 1 || cleanSummary.OriginalsKept != 0 {
		t.Fatalf("unexpected source deletion counters: %+v", cleanSummary)
	}
'@
$cliOriginalPattern = '(?s)if _, err := os\.Stat\(macroFile\); err != nil \{\s*t\.Fatalf\("original file was changed: %v", err\)\s*\}'
if ($cliTests -notmatch $cliOriginalPattern) { throw 'Không tìm thấy assertion giữ tệp gốc cũ trong CLI test.' }
$cliTests = [regex]::Replace($cliTests, $cliOriginalPattern, $newCliOriginalCheck)
Set-Content -Path $cliTestsPath -Value $cliTests -Encoding utf8

$corePath = '.\OfficeEngine\engine\office_core.go'
$core = Get-Content -Raw $corePath
$core = Replace-Required $core 'after.HasVBA || after.HasXLMMacro || after.HasActiveX || after.HasCustomUI || after.HasSignature' 'after.HasVBA || after.HasXLMMacro || after.HasActiveX || after.HasOLE || after.HasCustomUI || after.HasSignature' 'OLE post-clean validation'
$core = $core.Replace('gói kết quả vẫn còn thành phần VBA/ActiveX/Custom UI/chữ ký', 'gói kết quả vẫn còn thành phần VBA/XLM/ActiveX/OLE/Custom UI/chữ ký')
Set-Content -Path $corePath -Value $core -Encoding utf8

$cliPath = '.\OfficeEngine\cmd\redshield-office\main.go'
$cli = Get-Content -Raw $cliPath
$cli = $cli.Replace('item.NeedsClean = inspection.HasVBA || inspection.HasActiveX || inspection.HasCustomUI',
    'item.NeedsClean = inspection.HasVBA || inspection.HasXLMMacro || inspection.HasActiveX || inspection.HasCustomUI || inspection.HasOLE')
$cli = Replace-Required $cli 'out.Message = "Đã hoàn tất xử lý hàng loạt; bản gốc được giữ nguyên."' 'out.Message = fmt.Sprintf("Đã hoàn tất: %d bản sạch được tạo và xác minh; đã xóa %d tệp gốc tương ứng; giữ nguyên %d tệp gốc do bỏ qua hoặc có lỗi.", cleanSummary.Cleaned, cleanSummary.OriginalsDeleted, cleanSummary.OriginalsKept)' 'CLI result message'
Set-Content -Path $cliPath -Value $cli -Encoding utf8

$servicePath = '.\Wpf\Services\OfficeEngineService.cs'
$service = Get-Content -Raw $servicePath
$newStatus = @'
                "cleaned-original-deleted" => "Đã xác minh bản sạch và xóa bản gốc",
                "cleaned-original-kept" => "Đã tạo bản sạch; giữ bản gốc vì chưa thể xóa an toàn",
'@
$service = Replace-Required $service '"cleaned" => "Đã tạo bản sao không macro được hỗ trợ",' $newStatus.TrimEnd() 'Office outcome labels'
$service = Replace-Required $service '    public int Warnings { get; set; }' '    public int Warnings { get; set; }
    public int OriginalsDeleted { get; set; }
    public int OriginalsKept { get; set; }' 'Office clean summary DTO'
Set-Content -Path $servicePath -Value $service -Encoding utf8

$mainCodePath = '.\Wpf\MainWindow.xaml.cs'
$mainCode = Get-Content -Raw $mainCodePath
# 3.9's decorative motion hooks refer to a helper that is not part of the
# reconstructed source bundle. Remove these non-essential calls in this edition.
$mainCode = [regex]::Replace($mainCode, '(?ms)^\s*FrameworkElement\? activePage = page switch\s*\{.*?RedShieldUiMotion\.AttachButtons\(this\);\s*', '')
$mainCode = [regex]::Replace($mainCode, '(?m)^\s*RedShieldUiMotion\.(?:AttachButtons|Reveal)\([^;]*\);\s*\r?\n', '')
if ($mainCode.Contains('RedShieldUiMotion')) { throw 'Vẫn còn tham chiếu hiệu ứng giao diện không có trong bộ nguồn.' }
$oldConfirm = 'KHÁNG SINH VIRUS sẽ tạo các bản sao tài liệu đã loại bỏ VBA/ActiveX/Custom UI được hỗ trợ. Tệp gốc không bị sửa. Macro hợp lệ cũng sẽ bị loại khỏi bản sao; XLM và OLE nhúng có thể bị bỏ qua hoặc cần kiểm tra riêng.\n\nTiếp tục?'
$newConfirm = 'KHÁNG SINH VIRUS sẽ tạo bản sạch cho tài liệu có VBA/ActiveX được hỗ trợ, mở lại và xác minh bản sạch trước khi xử lý tệp nguồn. Chỉ khi bản sạch vượt qua xác minh và tệp nguồn không thay đổi, tệp gốc tương ứng mới bị xóa tự động.\n\nTệp có XLM, OLE nhúng, XLSB, định dạng Office cũ, lỗi hoặc không xác minh được sẽ được giữ nguyên. Macro và chữ ký số tài liệu hợp lệ cũng sẽ bị loại khỏi bản sạch.\n\nThao tác xóa tệp gốc là vĩnh viễn. Tiếp tục?'
$mainCode = Replace-Required $mainCode $oldConfirm $newConfirm 'Office cleanup confirmation'
$oldResult = '                    $"Đã hoàn tất xử lý Office.\n\nỨng viên: {clean.Candidates}\nTạo bản sao thành công: {clean.Cleaned}\nBỏ qua XLM: {clean.SkippedXLM}\nBỏ qua OLE: {clean.SkippedOLE}\nKhông hỗ trợ: {clean.SkippedUnsupported}\nThất bại: {clean.Failed}\nCảnh báo OLE còn lại: {clean.Warnings}\n\nBản gốc được giữ nguyên. Hãy kiểm tra từng đường dẫn kết quả trong danh sách.",'
$newResult = '                    $"Đã hoàn tất xử lý Office.\n\nỨng viên: {clean.Candidates}\nBản sạch đã tạo và xác minh: {clean.Cleaned}\nTệp gốc đã xóa sau xác minh: {clean.OriginalsDeleted}\nTệp gốc được giữ nguyên: {clean.OriginalsKept}\nBỏ qua XLM: {clean.SkippedXLM}\nBỏ qua OLE: {clean.SkippedOLE}\nKhông hỗ trợ: {clean.SkippedUnsupported}\nThất bại: {clean.Failed}\n\nCác bản gốc không đạt điều kiện an toàn sẽ được giữ lại. Hãy kiểm tra đường dẫn kết quả.",'
$mainCode = Replace-Required $mainCode $oldResult $newResult 'Office result dialog'
$oldSummary = 'OfficeSummaryText.Text = $"Đã tạo {c.Cleaned} bản sao · {c.Failed} thất bại · {c.SkippedXLM} bỏ qua XLM · {c.SkippedOLE} cần kiểm tra OLE.";'
$newSummary = 'OfficeSummaryText.Text = $"Bản sạch: {c.Cleaned} · Đã xóa gốc: {c.OriginalsDeleted} · Giữ gốc: {c.OriginalsKept} · Thất bại: {c.Failed} · Bỏ qua XLM/OLE: {c.SkippedXLM + c.SkippedOLE}.";'
$mainCode = Replace-Required $mainCode $oldSummary $newSummary 'Office summary row'
$mainCode = $mainCode.Replace('StartUsageTracking();', '')
$mainCode = [regex]::Replace($mainCode, '(?m)^\s*private readonly AppUsageService _appUsageService = AppUsageService\.Shared;\s*\r?\n', '')
$mainCode = [regex]::Replace($mainCode, '(?m)^\s*private bool _usageTrackingHooked;\s*\r?\n', '')
$mainCode = [regex]::Replace($mainCode, '(?ms)^\s*private\s+void\s+OpenPcCenter_Click\s*\([^)]*\)\s*=>\s*.*?;\s*', '')
$mainCode = [regex]::Replace($mainCode, '(?ms)^\s*private\s+void\s+OpenAiDefense_Click\s*\([^)]*\)\s*=>\s*.*?;\s*', '')
$mainCode = Remove-CSharpMethod $mainCode 'private void StartUsageTracking()'
Set-Content -Path $mainCodePath -Value $mainCode -Encoding utf8

$inlinePath = '.\Wpf\MainWindowInlineAi.cs'
$inline = @'
using System.Windows;
using System.Windows.Input;

namespace RedShield.Desktop;

public partial class MainWindow
{
    private void MinimizeMainWindow_Click(object sender, RoutedEventArgs e) =>
        WindowState = WindowState.Minimized;

    private void CloseMainWindow_Click(object sender, RoutedEventArgs e) =>
        Close();

    private void WindowDragSurface_MouseLeftButtonDown(object sender, MouseButtonEventArgs e)
    {
        if (e.ButtonState == MouseButtonState.Pressed)
        {
            try { DragMove(); }
            catch (InvalidOperationException) { }
        }
    }
}
'@
Set-Content -Path $inlinePath -Value $inline -Encoding utf8

foreach ($unused in @(
    '.\Wpf\AiDefenseWindow.cs', '.\Wpf\PcCenterWindow.cs',
    '.\Wpf\Services\AiAssistantService.cs', '.\Wpf\Services\AiDefenseService.cs',
    '.\Wpf\Services\PcDiagnosticsService.cs', '.\Wpf\Services\AppUsageService.cs',
    '.\Wpf\Services\SafeCacheCleanupService.cs'
)) { if (Test-Path $unused) { Remove-Item $unused -Force } }

# Remove AI/PC navigation and assign stable automation IDs to Office actions.
$mainXamlPath = '.\Wpf\MainWindow.xaml'
$xml = [System.Xml.XmlDocument]::new()
$xml.PreserveWhitespace = $true
$xml.Load((Resolve-Path $mainXamlPath))
$ns = [System.Xml.XmlNamespaceManager]::new($xml.NameTable)
$ns.AddNamespace('x', 'http://schemas.microsoft.com/winfx/2006/xaml')
$removeButtonXPath = "//*[local-name()='Button' and (@Tag='PcCenter' or @Click='OpenAiDefenseInline_Click' or @Click='OpenPcCenterInline_Click' or @Click='OpenAiDefense_Click' or @Click='OpenPcCenter_Click' or @AutomationProperties.AutomationId='OpenAiDefenseInline' or @AutomationProperties.AutomationId='OpenPcCenterInline' or @AutomationProperties.AutomationId='NavPcCenter' or @AutomationProperties.AutomationId='NavAiDefense')]"
foreach ($button in @($xml.SelectNodes($removeButtonXPath))) {
    if ($null -ne $button.ParentNode) { [void]$button.ParentNode.RemoveChild($button) }
}
foreach ($name in @('NavAiDefense','NavPcCenter')) {
    $node = $xml.SelectSingleNode("//*[@x:Name='$name']", $ns)
    if ($null -ne $node -and $null -ne $node.ParentNode) { [void]$node.ParentNode.RemoveChild($node) }
}
# Remove obsolete dashboard cards by deleting their containing Border, not
# merely hiding the action button inside them.
foreach ($label in @('AI Defense','Trung tâm PC')) {
    $textNode = $xml.SelectSingleNode("//*[local-name()='TextBlock' and @Text='$label']")
    if ($null -ne $textNode) {
        $container = $textNode.ParentNode
        while ($null -ne $container -and $container.LocalName -ne 'Border') { $container = $container.ParentNode }
        if ($null -ne $container -and $null -ne $container.ParentNode) {
            [void]$container.ParentNode.RemoveChild($container)
        }
    }
}
$navOffice = $xml.SelectSingleNode("//*[@x:Name='NavOffice']", $ns)
if ($null -eq $navOffice) { $navOffice = $xml.SelectSingleNode("//*[local-name()='Button' and @Tag='Office']") }
if ($null -eq $navOffice) { throw 'Không tìm thấy mục điều hướng Office.' }
$navOffice.SetAttribute('AutomationProperties.AutomationId', 'NavOffice')
$analyzeButton = $xml.SelectSingleNode("//*[local-name()='Button' and @Click='OfficeAnalyze_Click']")
$cleanButton = $xml.SelectSingleNode("//*[local-name()='Button' and @Click='OfficeClean_Click']")
if ($null -eq $analyzeButton -or $null -eq $cleanButton) { throw 'Không tìm thấy hai thao tác phân tích/làm sạch Office.' }
$analyzeButton.SetAttribute('AutomationProperties.AutomationId', 'OfficeAnalyzeAction')
$cleanButton.SetAttribute('AutomationProperties.AutomationId', 'OfficeCleanAction')
$analyzeButton.InnerText = 'Phân tích tài liệu Office'
$cleanButton.InnerText = 'Làm sạch macro & thay tệp gốc'
foreach ($node in $xml.SelectNodes("//*[local-name()='TextBlock']")) {
    switch -Exact ($node.GetAttribute('Text')) {
        'Office & Macro' { $node.SetAttribute('Text', 'Sửa chữa tệp Office') }
        'Phân tích cấu trúc Office' { $node.SetAttribute('Text', 'Phân tích tài liệu Office') }
        'Tạo bản sao không macro' { $node.SetAttribute('Text', 'Làm sạch macro & thay tệp gốc') }
    }
}
$officePage = $xml.SelectSingleNode("//*[@x:Name='OfficePage']", $ns)
if ($null -eq $officePage) { throw 'Không tìm thấy trang làm sạch Office.' }
foreach ($node in $officePage.SelectNodes(".//*[local-name()='TextBlock']")) {
    if ($node.GetAttribute('Text') -like '*tạo bản sao đã loại bỏ các thành phần macro được hỗ trợ*') {
        $node.SetAttribute('Text', 'Quét Word, Excel và PowerPoint; chỉ tạo bản sạch cho định dạng được hỗ trợ và xác minh trước khi xóa bản gốc.')
    }
}
foreach ($forbidden in @('OpenAiDefenseInline_Click','OpenPcCenterInline_Click','OpenAiDefense_Click','OpenPcCenter_Click','AI Defense','Trung tâm PC')) {
    if ($xml.OuterXml.Contains($forbidden)) { throw "Nút hoặc thẻ giao diện lỗi thời vẫn còn: $forbidden" }
}
$xml.DocumentElement.SetAttribute('Title', "KHÁNG SINH VIRUS $Version · DUY")
$xml.Save((Resolve-Path $mainXamlPath))

# Purple/black surfaces and lavender foregrounds; preserve semantic status colors.
$themePairs = @(
    @('#0F9388','#A855F7'), @('#0B766F','#7C3AED'), @('#42D8C0','#C084FC'),
    @('#50CDBD','#B56CFF'), @('#58DCC8','#C084FC'), @('#49D6B9','#B56CFF'),
    @('#0A1D31','#090510'), @('#0A1E33','#12091D'), @('#102C43','#1A1028'),
    @('#123A50','#221430'), @('#0E555C','#2A173D'), @('#183F51','#2E1B45'),
    @('#1E4A60','#4A2A68'), @('#2D6B77','#75449B'), @('#F3F7FB','#0D0815'),
    @('#F3F7FA','#0D0815'), @('#FCFDFE','#171021'), @('#FBFCFE','#171021'),
    @('#F5F9FC','#1C1427'), @('#F7FAFC','#21162F'), @('#EAF7F4','#251832'),
    @('#E5FAF5','#281738'), @('#EFFAF8','#251832'), @('#E7F8F4','#251832'),
    @('#E7EDF1','#38264F'), @('#E2EAF1','#39284B'), @('#E8EAF0','#38264F'),
    @('#EEF0F4','#38264F'), @('#E0EAF1','#49305D'), @('#DDE5E9','#49305D'),
    @('#DDE7EF','#49305D'), @('#17283C','#F2ECFF'), @('#172A3F','#F2ECFF'),
    @('#1D3147','#F2ECFF'), @('#1F3449','#F2ECFF'), @('#1F354A','#F2ECFF'),
    @('#1E354A','#EFE8FA'), @('#303849','#ECE2FA'), @('#2A4055','#E8DDF5'),
    @('#536A7E','#C3B4D3'), @('#596273','#C8BBD7'), @('#687284','#BBAFCB'),
    @('#718499','#B8A5CC'), @('#718391','#B8A5CC'), @('#8293A4','#AE9CBD'),
    @('#8394A5','#B8A8C8'), @('#8494A5','#B8A8C8'), @('#858D9C','#AE9CBD'),
    @('#9299A7','#A995BE'), @('#7A8293','#B4A4C8'), @('#7A8B98','#B3A2C8'),
    @('#8A92A1','#B8A8C8'), @('#8294A6','#AE9CBD'), @('#718AA0','#B8A5CC'),
    @('#60758A','#C3B4D3'), @('#64768A','#B8A5CC')
)
foreach ($path in @('.\Wpf\App.xaml', '.\Wpf\MainWindow.xaml')) {
    $xamlText = Get-Content -Raw $path
    foreach ($pair in $themePairs) { $xamlText = $xamlText.Replace($pair[0], $pair[1]) }
    $xamlText = [regex]::Replace($xamlText, '(Background|BorderBrush)="White"', '$1="#171021"')
    $xamlText = [regex]::Replace($xamlText, '(Background|BorderBrush)="#FFFFFF"', '$1="#171021"')
    $xamlText = [regex]::Replace($xamlText, '(<Setter Property="Background" Value=)"White"', '$1"#171021"')
    $xamlText = [regex]::Replace($xamlText, '(<Setter Property="Background" Value=)"#FFFFFF"', '$1"#171021"')
    Set-Content -Path $path -Value $xamlText -Encoding utf8
}

# Normalize every remaining light surface / low-contrast text color in XAML.
$backgroundMap = @{
    '#F0F3F4'='#090510'; '#F2F5F6'='#090510'; '#F4F6F7'='#12091D';
    '#F8F9FC'='#171021'; '#FAFAFA'='#171021'; '#FFFFFF'='#171021';
    '#F5F6F6'='#171021'; '#FFF8EB'='#21162F'; '#F4E5E8'='#38264F';
    '#F2FFFC'='#21162F'; '#F4F6F7'='#12091D'; '#DDE8EF'='#38264F';
    '#D9DDE0'='#38264F'; '#E5EBF1'='#49305D'; '#E1EAF1'='#49305D'
}
$foregroundMap = @{
    '#43596D'='#F2ECFF'; '#8293A3'='#B8A5CC'; '#8FA6B9'='#B8A5CC';
    '#7991A7'='#B8A5CC'; '#8EA8BD'='#B8A5CC'; '#A8BDCE'='#C8BBD7';
    '#6F8194'='#C8BBD7'; '#728499'='#B8A5CC'; '#6D8094'='#B8A5CC';
    '#97A6B4'='#C8BBD7'; '#747C82'='#C8BBD7'; '#30363A'='#F2ECFF';
    '#282B30'='#F2ECFF'; '#687078'='#C8BBD7'; '#687589'='#B8A5CC';
    '#8091A2'='#B8A5CC'; '#52786F'='#C8BBD7'; '#147C72'='#C084FC';
    '#167D72'='#C084FC'; '#8B9AAA'='#B8A5CC'; '#174E5A'='#221430';
    '#25384D'='#F2ECFF'; '#6F8194'='#C8BBD7'; '#687589'='#B8A5CC'
}
$borderMap = @{
    '#D9DDE0'='#49305D'; '#D8E3EC'='#49305D'; '#E1EAF1'='#49305D';
    '#E5EBF1'='#49305D'; '#C6EDE4'='#A855F7'; '#B5F7EC'='#A855F7'
}
$purpleAccentMap = @{
    '#159F94'='#A855F7'; '#159C81'='#A855F7'; '#0F766E'='#7C3AED';
    '#2F7882'='#75449B'; '#5AB9B3'='#A855F7'; '#78DCCC'='#C084FC';
    '#7BE3D1'='#C084FC'; '#9FEADB'='#C084FC'; '#D5FFF8'='#F2ECFF';
    '#D5FFF6'='#F2ECFF'; '#F2FFFC'='#F2ECFF'; '#B5F7EC'='#A855F7';
    '#8CDCCF'='#C084FC'; '#A6F2E6'='#C084FC'; '#B8EAE2'='#C084FC';
    '#65E4CE'='#C084FC'; '#D8A64E'='#C084FC'; '#75D9CB'='#A855F7'
}
foreach ($themePath in @('.\Wpf\App.xaml', '.\Wpf\MainWindow.xaml')) {
    $doc = [System.Xml.XmlDocument]::new()
    $doc.PreserveWhitespace = $true
    $doc.Load((Resolve-Path $themePath))
    foreach ($node in $doc.SelectNodes('//*')) {
        foreach ($attribute in @($node.Attributes)) {
            $value = $attribute.Value.ToUpperInvariant()
            switch ($attribute.LocalName) {
                'Background' {
                    if ($backgroundMap.ContainsKey($value)) { $attribute.Value = $backgroundMap[$value] }
                }
                'Foreground' {
                    if ($foregroundMap.ContainsKey($value)) { $attribute.Value = $foregroundMap[$value] }
                    elseif ($purpleAccentMap.ContainsKey($value)) { $attribute.Value = $purpleAccentMap[$value] }
                }
                'BorderBrush' {
                    if ($borderMap.ContainsKey($value)) { $attribute.Value = $borderMap[$value] }
                    elseif ($purpleAccentMap.ContainsKey($value)) { $attribute.Value = $purpleAccentMap[$value] }
                }
                'Fill' {
                    if ($purpleAccentMap.ContainsKey($value)) { $attribute.Value = $purpleAccentMap[$value] }
                }
                'Stroke' {
                    if ($purpleAccentMap.ContainsKey($value)) { $attribute.Value = $purpleAccentMap[$value] }
                }
            }
        }
        if ($node.LocalName -eq 'Setter') {
            $property = $node.GetAttribute('Property')
            $value = $node.GetAttribute('Value').ToUpperInvariant()
            switch ($property) {
                'Background' {
                    if ($backgroundMap.ContainsKey($value)) { $node.SetAttribute('Value', $backgroundMap[$value]) }
                    elseif ($purpleAccentMap.ContainsKey($value)) { $node.SetAttribute('Value', $purpleAccentMap[$value]) }
                }
                'Foreground' {
                    if ($foregroundMap.ContainsKey($value)) { $node.SetAttribute('Value', $foregroundMap[$value]) }
                    elseif ($purpleAccentMap.ContainsKey($value)) { $node.SetAttribute('Value', $purpleAccentMap[$value]) }
                }
                'BorderBrush' {
                    if ($borderMap.ContainsKey($value)) { $node.SetAttribute('Value', $borderMap[$value]) }
                    elseif ($purpleAccentMap.ContainsKey($value)) { $node.SetAttribute('Value', $purpleAccentMap[$value]) }
                }
            }
        }
        if ($node.LocalName -eq 'Color') {
            $value = $node.InnerText.ToUpperInvariant()
            if ($purpleAccentMap.ContainsKey($value)) { $node.InnerText = $purpleAccentMap[$value] }
            elseif ($foregroundMap.ContainsKey($value)) { $node.InnerText = $foregroundMap[$value] }
            elseif ($backgroundMap.ContainsKey($value)) { $node.InnerText = $backgroundMap[$value] }
        }
    }
    $doc.Save((Resolve-Path $themePath))
}

# Replace the medical-cross sidebar mark and sparkle title mark with the DUY monogram.
$brandDoc = [System.Xml.XmlDocument]::new()
$brandDoc.PreserveWhitespace = $true
$brandDoc.Load((Resolve-Path $mainXamlPath))
$sidebarLogo = $brandDoc.SelectSingleNode("//*[local-name()='Border' and @Width='44' and @Height='44']")
if ($null -eq $sidebarLogo) { throw 'Không tìm thấy biểu tượng sidebar 44x44 để đổi thành DUY.' }
$logoFragment = [System.Xml.XmlDocument]::new()
$logoFragment.LoadXml('<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="44" Height="44" CornerRadius="13" Background="#F3E8FF" BorderBrush="#A855F7" BorderThickness="2" VerticalAlignment="Center"><TextBlock Text="DUY" FontSize="10" FontWeight="ExtraBold" Foreground="#090510" HorizontalAlignment="Center" VerticalAlignment="Center"><TextBlock.Effect><DropShadowEffect Color="#A855F7" BlurRadius="0" ShadowDepth="0" /></TextBlock.Effect></TextBlock></Border>')
[void]$sidebarLogo.ParentNode.ReplaceChild($brandDoc.ImportNode($logoFragment.DocumentElement, $true), $sidebarLogo)
$titleMark = $brandDoc.SelectSingleNode("//*[local-name()='Border' and @Width='19' and @Height='19']")
if ($null -ne $titleMark) {
    $titleMark.SetAttribute('Background', '#F3E8FF')
    $titleMark.SetAttribute('BorderBrush', '#A855F7')
    $titleMark.SetAttribute('BorderThickness', '1')
    while ($titleMark.HasChildNodes) { [void]$titleMark.RemoveChild($titleMark.FirstChild) }
    $markText = $brandDoc.CreateElement('TextBlock', $brandDoc.DocumentElement.NamespaceURI)
    $markText.SetAttribute('Text', 'DUY')
    $markText.SetAttribute('FontSize', '5')
    $markText.SetAttribute('FontWeight', 'ExtraBold')
    $markText.SetAttribute('Foreground', '#090510')
    $markText.SetAttribute('HorizontalAlignment', 'Center')
    $markText.SetAttribute('VerticalAlignment', 'Center')
    [void]$titleMark.AppendChild($markText)
}
$brandDoc.Save((Resolve-Path $mainXamlPath))

# Draw the app icon with DUY black glyphs and a violet outline.
$iconPath = '.\Assets\RedShield_2.0.ico'
$pngPath = Join-Path $env:TEMP 'duy-purple-icon.png'
Add-Type -AssemblyName System.Drawing
$bitmap = [System.Drawing.Bitmap]::new(256, 256, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
$graphics.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$graphics.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
$graphics.Clear([System.Drawing.Color]::FromArgb(250, 246, 255))
$round = [System.Drawing.Drawing2D.GraphicsPath]::new()
$round.AddArc(18,18,54,54,180,90); $round.AddArc(184,18,54,54,270,90)
$round.AddArc(184,184,54,54,0,90); $round.AddArc(18,184,54,54,90,90); $round.CloseFigure()
foreach ($width in @(18,12,7)) {
    $alpha = if ($width -eq 18) { 35 } elseif ($width -eq 12) { 75 } else { 150 }
    $pen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb($alpha,168,85,247), [single]$width)
    $graphics.DrawPath($pen, $round); $pen.Dispose()
}
$outerPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,124,58,237), [single]5)
$graphics.DrawPath($outerPen, $round); $outerPen.Dispose()
$fontFamily = [System.Drawing.FontFamily]::new('Arial')
$format = [System.Drawing.StringFormat]::new()
$format.Alignment = [System.Drawing.StringAlignment]::Center
$format.LineAlignment = [System.Drawing.StringAlignment]::Center
$textPath = [System.Drawing.Drawing2D.GraphicsPath]::new()
$textPath.AddString('DUY', $fontFamily, [int][System.Drawing.FontStyle]::Bold, 65, [System.Drawing.RectangleF]::new(28,76,200,100), $format)
$graphics.FillPath([System.Drawing.Brushes]::Black, $textPath)
$textPen = [System.Drawing.Pen]::new([System.Drawing.Color]::FromArgb(255,168,85,247), [single]4)
$graphics.DrawPath($textPen, $textPath)
$textPen.Dispose(); $textPath.Dispose(); $fontFamily.Dispose(); $format.Dispose()
$bitmap.Save($pngPath, [System.Drawing.Imaging.ImageFormat]::Png)
$graphics.Dispose(); $bitmap.Dispose()
$pngBytes = [System.IO.File]::ReadAllBytes($pngPath)
$stream = [System.IO.MemoryStream]::new()
$writer = [System.IO.BinaryWriter]::new($stream)
$writer.Write([byte[]](0,0,1,0,1,0))
$writer.Write([byte]0); $writer.Write([byte]0); $writer.Write([byte]0); $writer.Write([byte]0)
$writer.Write([UInt16]1); $writer.Write([UInt16]32)
$writer.Write([UInt32]$pngBytes.Length); $writer.Write([UInt32]22)
$writer.Write($pngBytes); $writer.Flush()
[System.IO.File]::WriteAllBytes($iconPath, $stream.ToArray())
$writer.Dispose(); $stream.Dispose()
Remove-Item $pngPath -Force

$projectPath = '.\Wpf\RedShield.Desktop.csproj'
$project = Get-Content -Raw $projectPath
$project = [regex]::Replace($project, '<Version>[^<]+</Version>', "<Version>$Version</Version>")
Set-Content -Path $projectPath -Value $project -Encoding utf8
$installerPath = '.\Installer\RedShield.iss'
$installer = (Get-Content -Raw $installerPath).Replace('AppVersion=4.3.1', "AppVersion=$Version")
Set-Content -Path $installerPath -Value $installer -Encoding utf8

[xml]$null = Get-Content -Raw '.\Wpf\App.xaml'
[xml]$null = Get-Content -Raw $mainXamlPath
$finalMain = Get-Content -Raw $mainXamlPath
$finalCode = Get-Content -Raw $mainCodePath
$finalInline = Get-Content -Raw $inlinePath
$finalBatch = Get-Content -Raw $batchPath
if ($finalMain.Contains('OpenAiDefenseInline') -or $finalMain.Contains('OpenPcCenterInline') -or $finalMain.Contains('NavAiDefense') -or $finalMain.Contains('NavPcCenter')) { throw 'Vẫn còn nút AI hoặc Trung tâm PC trong giao diện.' }
if ($finalCode.Contains('EnsureLicensed') -or $finalCode.Contains('LicenseService') -or $finalCode.Contains('StartUsageTracking') -or $finalCode.Contains('AppUsageService')) { throw 'Vẫn còn cơ chế kích hoạt hoặc theo dõi sử dụng không cần thiết.' }
if ($finalInline.Contains('AiDefenseView') -or $finalInline.Contains('PcCenterView')) { throw 'Vẫn còn mã khởi tạo AI/PC trong MainWindow.' }
foreach ($required in @('hashRegularOfficeFile', 'verifiedMacroFreeOutput', 'OriginalsDeleted', 'OriginalsKept', 'os.Remove(item.Path)')) {
    if (-not $finalBatch.Contains($required)) { throw "Luồng xóa bản gốc chưa đủ điều kiện: $required" }
}
if (-not $finalMain.Contains('AutomationProperties.AutomationId="NavOffice"') -or -not $finalMain.Contains('AutomationProperties.AutomationId="OfficeCleanAction"') -or -not $finalMain.Contains('Sửa chữa tệp Office')) { throw 'Các điểm điều hướng và làm sạch Office chưa hoàn chỉnh.' }
if (-not (Test-Path $iconPath) -or (Get-Item $iconPath).Length -lt 1000) { throw 'Không tạo được biểu tượng DUY.' }
Write-Host "KHÁNG SINH VIRUS $Version DUY Repair Suite: no AI/activation, dark-purple UI, verified Office output before source deletion."
