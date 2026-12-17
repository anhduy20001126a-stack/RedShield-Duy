package officeengine

import (
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
)

// OfficeBatchCleanSummaryWithDeletion adds explicit accounting for source files
// that were removed only after the clean copy was independently re-opened and
// checked. The embedded summary preserves the existing batch result fields.
type OfficeBatchCleanSummaryWithDeletion struct {
	OfficeBatchCleanSummary
	OriginalsDeleted  int
	OriginalsRetained int
}

// BatchCleanOfficeItemsAndDeleteOriginals is the production folder-cleanup path.
// It retains the existing conservative cleaner, then removes a VBA source only
// when the generated copy is readable, free of all recognized active parts and
// OLE, and the source has not changed since the operation began.
func BatchCleanOfficeItemsAndDeleteOriginals(items []OfficeScanItem, progress func(string)) ([]OfficeScanItem, OfficeBatchCleanSummaryWithDeletion) {
	sourceHashes := make([]string, len(items))
	hashErrors := make([]error, len(items))

	for i, item := range items {
		if item.NeedsClean && item.Inspection.HasVBA && !item.Inspection.HasXLMMacro {
			sourceHashes[i], hashErrors[i] = fingerprintRegularOfficeFile(item.Path)
		}
	}

	updated, baseSummary := BatchCleanOfficeItems(items, progress)
	summary := OfficeBatchCleanSummaryWithDeletion{
		OfficeBatchCleanSummary: baseSummary,
	}

	for i := range updated {
		item := &updated[i]
		hasMacro := item.Inspection.HasVBA || item.Inspection.HasXLMMacro
		if !hasMacro {
			continue
		}

		if item.Outcome != "cleaned" {
			summary.OriginalsRetained++
			continue
		}

		// XLM and embedded OLE require separate handling. Never delete the
		// source document when either remains, even if a partial copy exists.
		if item.Inspection.HasXLMMacro || item.Inspection.HasOLE {
			item.Outcome = "cleaned-original-retained"
			item.Err = "Đã tạo bản sao nhưng phát hiện XLM hoặc OLE nhúng; tệp gốc được giữ lại để kiểm tra riêng."
			summary.OriginalsRetained++
			summary.Warnings++
			if progress != nil {
				progress("GIỮ TỆP GỐC DO XLM/OLE CẦN KIỂM TRA RIÊNG: " + item.Path)
			}
			continue
		}

		if hashErrors[i] != nil || sourceHashes[i] == "" {
			item.Outcome = "cleaned-original-retained"
			item.Err = "Đã tạo bản sao nhưng không thể xác minh dấu vân tay tệp gốc; tệp gốc được giữ lại: " + errorText(hashErrors[i])
			summary.OriginalsRetained++
			summary.Warnings++
			continue
		}

		if err := removeOriginalAfterVerifiedCleanCopy(item.Path, item.OutputPath, sourceHashes[i], os.Remove); err != nil {
			item.Outcome = "cleaned-original-retained"
			item.Err = "Đã tạo bản sao nhưng không xóa tệp gốc vì bước xác minh cuối không đạt: " + err.Error()
			summary.OriginalsRetained++
			summary.Warnings++
			if progress != nil {
				progress("GIỮ TỆP GỐC DO XÁC MINH CUỐI KHÔNG ĐẠT: " + item.Path + " — " + err.Error())
			}
			continue
		}

		item.Outcome = "cleaned-original-deleted"
		summary.OriginalsDeleted++
		if progress != nil {
			progress("ĐÃ XÁC MINH BẢN SẠCH VÀ XÓA TỆP GỐC CÓ VBA: " + item.Path)
		}
	}

	return updated, summary
}

func errorText(err error) string {
	if err == nil {
		return "không rõ nguyên nhân"
	}
	return err.Error()
}

func fingerprintRegularOfficeFile(path string) (string, error) {
	info, err := os.Lstat(path)
	if err != nil {
		return "", err
	}
	if !info.Mode().IsRegular() {
		return "", fmt.Errorf("tệp gốc không phải tệp thông thường hoặc là liên kết")
	}

	file, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer file.Close()

	hash := sha256.New()
	if _, err = io.Copy(hash, file); err != nil {
		return "", err
	}
	return hex.EncodeToString(hash.Sum(nil)), nil
}

// removeOriginalAfterVerifiedCleanCopy is deliberately injectable for tests.
// The source is only removed after the destination has been re-opened and
// inspected, and after the source fingerprint is checked again.
func removeOriginalAfterVerifiedCleanCopy(sourcePath, outputPath, expectedSourceHash string, removeFile func(string) error) error {
	if strings.TrimSpace(sourcePath) == "" || strings.TrimSpace(outputPath) == "" {
		return fmt.Errorf("thiếu đường dẫn tệp gốc hoặc bản sao")
	}
	if expectedSourceHash == "" {
		return fmt.Errorf("không có dấu vân tay ban đầu của tệp gốc")
	}

	sourceAbs, err := filepath.Abs(sourcePath)
	if err != nil {
		return err
	}
	outputAbs, err := filepath.Abs(outputPath)
	if err != nil {
		return err
	}
	if strings.EqualFold(filepath.Clean(sourceAbs), filepath.Clean(outputAbs)) {
		return fmt.Errorf("đường dẫn bản sao trùng với tệp gốc")
	}

	outputInfo, err := os.Lstat(outputAbs)
	if err != nil {
		return fmt.Errorf("không tìm thấy bản sao đã tạo: %w", err)
	}
	if !outputInfo.Mode().IsRegular() || outputInfo.Size() == 0 {
		return fmt.Errorf("bản sao không phải tệp thông thường hoặc có kích thước rỗng")
	}

	outputInspection, err := InspectOfficeFile(outputAbs)
	if err != nil {
		return fmt.Errorf("không mở lại được bản sao để xác minh: %w", err)
	}
	if outputInspection.HasVBA || outputInspection.HasXLMMacro ||
		outputInspection.HasActiveX || outputInspection.HasCustomUI ||
		outputInspection.HasSignature || outputInspection.HasOLE {
		return fmt.Errorf("bản sao vẫn chứa thành phần chủ động, chữ ký hoặc OLE cần kiểm tra")
	}

	currentSourceHash, err := fingerprintRegularOfficeFile(sourceAbs)
	if err != nil {
		return fmt.Errorf("không thể kiểm tra lại tệp gốc: %w", err)
	}
	if !strings.EqualFold(currentSourceHash, expectedSourceHash) {
		return fmt.Errorf("tệp gốc đã thay đổi trong lúc xử lý; giữ nguyên tệp gốc")
	}

	if removeFile == nil {
		removeFile = os.Remove
	}
	if err := removeFile(sourceAbs); err != nil {
		return fmt.Errorf("không xóa được tệp gốc: %w", err)
	}
	return nil
}
