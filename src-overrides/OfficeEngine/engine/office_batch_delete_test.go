package officeengine

import (
	"errors"
	"os"
	"testing"
)

func TestBatchCleanDeletesVBAOriginalOnlyAfterVerifiedCleanCopy(t *testing.T) {
	source := makeOfficeFixture(t, ".docm", true)
	inspection, err := InspectOfficeFile(source)
	if err != nil {
		t.Fatal(err)
	}
	if !inspection.HasVBA {
		t.Fatalf("fixture should contain VBA: %+v", inspection)
	}

	items := []OfficeScanItem{{
		Path: source, Extension: ".docm", Inspection: inspection, NeedsClean: true,
	}}
	updated, summary := BatchCleanOfficeItemsAndDeleteOriginals(items, nil)

	if summary.Cleaned != 1 || summary.OriginalsDeleted != 1 || summary.OriginalsRetained != 0 {
		t.Fatalf("unexpected cleanup summary: %+v", summary)
	}
	if updated[0].Outcome != "cleaned-original-deleted" || updated[0].OutputPath == "" {
		t.Fatalf("expected verified clean output and deleted source: %+v", updated[0])
	}
	if _, err := os.Stat(source); !os.IsNotExist(err) {
		t.Fatalf("VBA source should be removed only after verified output; stat error=%v", err)
	}
	outputInspection, err := InspectOfficeFile(updated[0].OutputPath)
	if err != nil {
		t.Fatal(err)
	}
	if outputInspection.HasVBA || outputInspection.HasXLMMacro || outputInspection.HasActiveX ||
		outputInspection.HasCustomUI || outputInspection.HasSignature || outputInspection.HasOLE {
		t.Fatalf("verified output still contains active or embedded components: %+v", outputInspection)
	}
}

func TestBatchCleanKeepsOriginalWhenCopyCreationFails(t *testing.T) {
	source := t.TempDir() + string(os.PathSeparator) + "broken.docm"
	if err := os.WriteFile(source, []byte("not an Office ZIP package"), 0600); err != nil {
		t.Fatal(err)
	}
	items := []OfficeScanItem{{
		Path: source, Extension: ".docm", Inspection: OfficeInspection{HasVBA: true}, NeedsClean: true,
	}}
	updated, summary := BatchCleanOfficeItemsAndDeleteOriginals(items, nil)

	if summary.Failed != 1 || summary.OriginalsDeleted != 0 || summary.OriginalsRetained != 1 {
		t.Fatalf("unexpected failure summary: %+v", summary)
	}
	if updated[0].Outcome != "failed" {
		t.Fatalf("expected failed outcome: %+v", updated[0])
	}
	if _, err := os.Stat(source); err != nil {
		t.Fatalf("original must remain after failed copy creation: %v", err)
	}
}

func TestRemoveOriginalKeepsSourceWhenDeleteFails(t *testing.T) {
	source := makeOfficeFixture(t, ".docm", true)
	expectedHash, err := fingerprintRegularOfficeFile(source)
	if err != nil {
		t.Fatal(err)
	}
	output, _, err := CleanOfficeCopy(source)
	if err != nil {
		t.Fatal(err)
	}
	removeFailure := func(string) error { return errors.New("simulated delete failure") }
	err = removeOriginalAfterVerifiedCleanCopy(source, output, expectedHash, removeFailure)
	if err == nil {
		t.Fatal("expected injected delete error")
	}
	if _, statErr := os.Stat(source); statErr != nil {
		t.Fatalf("source must remain after delete failure: %v", statErr)
	}
}

func TestRemoveOriginalRefusesWhenSourceChangesAfterCopy(t *testing.T) {
	source := makeOfficeFixture(t, ".docm", true)
	expectedHash, err := fingerprintRegularOfficeFile(source)
	if err != nil {
		t.Fatal(err)
	}
	output, _, err := CleanOfficeCopy(source)
	if err != nil {
		t.Fatal(err)
	}
	file, err := os.OpenFile(source, os.O_APPEND|os.O_WRONLY, 0)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = file.Write([]byte("changed after scan")); err != nil {
		t.Fatal(err)
	}
	if err = file.Close(); err != nil {
		t.Fatal(err)
	}

	err = removeOriginalAfterVerifiedCleanCopy(source, output, expectedHash, os.Remove)
	if err == nil {
		t.Fatal("expected source fingerprint mismatch")
	}
	if _, statErr := os.Stat(source); statErr != nil {
		t.Fatalf("changed original must be retained: %v", statErr)
	}
}
