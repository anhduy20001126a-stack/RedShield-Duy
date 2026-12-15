# RED SHIELD 3.9 – Unified Motion & Interaction

**Tác giả: Nguyễn Anh Duy**

RED SHIELD is a Windows x64 security and PC-care workspace combining Microsoft Defender with explainable local file triage, a compact PC Center, hardware inventory, an explainable health checklist, foreground-app time tracking and daily reminder limits, preview-first cache cleanup, user-confirmed quarantine, Vietnamese guidance, offline licensing and verified software updates.

## What's new in 3.9
- **Scan workspace redesigned with a precise hierarchy**: flat scan-mode rows on the left, one prominent RED scan action on the right, quiet status/progress below the action, and five stable navigation destinations.
- **Custom target panel is contextual**: the file/folder list stays hidden for Quick Scan and Full Scan, and appears only after the user selects “Chọn tệp hoặc thư mục”.
- **Less visual noise**: the oversized always-visible target box and dense scan-statistics card are removed from the idle home screen; detailed scan records remain in Nhật ký.
- **Header refined**: compact RED SHIELD identity, short license state with a full tooltip and direct Bảo mật/Công cụ/Trợ giúp shortcuts.
- **Support and setup area**: a compact help strip occupies the former dead space on the left; scan configuration remains a separate, aligned action row.
- **Typography and controls**: flat radio states, contextual guidance that changes with the selected scan mode, readable white header shortcuts, consistent Segoe UI hierarchy, restrained borders and a single RED primary-action treatment.
- **Five-item navigation retained**: Quét, Nâng cao, Nhật ký, Bản quyền and Trợ giúp.
- **Publisher status remains transparent**: without a CA-issued certificate, the Setup and Portable packages are unsigned and Windows may display Unknown Publisher.
- **Existing protection services retained**: Defender scanning, Office/Macro, Windows Security, Quarantine, AI Defense, PC Center, reporting, licensing and update checks.

- **Unified interface**: consistent light visual language across Dashboard, AI Defense and PC Center; compact responsive windows; clear active navigation; styled controls and cards.
- **AI Defense tabs**: explicit header template to prevent theme-dependent blank tabs; file analysis and assistant pages use matching cards, fields and buttons.
- **PC Center**: redesigned workspace with the shared light design system: overview, PC Health, App Usage, Safe Cache Cleanup and a built-in Vietnamese user guide.
- **PC Health**: reads CPU, GPU where available, RAM, Windows, fixed-disk capacity, uptime, basic startup entries, Defender and Firewall posture, and active Defender threat history. Each issue includes evidence and a remediation suggestion.
- **Defender Full Scan**: a separate, user-confirmed full-system malware scan using Microsoft Defender. Defender may remediate detections according to Windows policy; review Protection History after the scan.
- **App Usage**: foreground-process time accounting while RED SHIELD is running, plus per-app daily reminder limits. Stores executable names and durations only; no window titles, keystrokes, URLs or document content. Limits notify in PC Center and do not forcibly close apps.
- **Safe Cache Cleanup**: allowlisted user temp, DirectX shader cache and Edge/Chrome Cache_Data; previews candidate files and estimated freed bytes before explicit confirmation. Documents, Downloads, cookies, browser history, passwords and profile data are not targets.
- **AI Defense file picker**: filters for executables/scripts, Office/PDF, archives, images/media and all files; supports folder selection for Defender scanning.
- **More transparent local triage**: SHA-256 covers the whole selected file; static heuristic samples up to 1 MiB from file head, middle and tail. The UI shows sampled bytes and analysis time.
- **Office/Macro Defender scan**: run Microsoft Defender against the selected Office files and folders, including documents containing VBA or other active content. The result shows exit codes and directs the user to Windows Security Protection History; exit code 0 is not presented as proof that a file is clean.
- **Deep scan**: a separate explicit Microsoft Defender scan of the full selected file/folder. Audit mode uses -DisableRemediation; normal remediation requires a separate confirmation.
- Windows CI tests PC hardware reading, cache-plan allowlist, foreground usage service, daily-limit persistence and multi-point AI sample detection.

## RED SHIELD 3.9 UI polish

- **Unified design language across every workspace**: red brand accent, graphite navigation rails, consistent selected states, neutral content surfaces and readable status colors in the main window, AI Defense and PC Center.
- **Short, restrained transitions**: pages use a 175–190 ms fade/slide reveal; buttons give a brief press response. Animations automatically disable when the Windows client-area animation preference is off.
- **Keyboard accessibility**: a visible red focus ring for buttons and clearer hover/selected states for list items.
- **Better small-screen behavior**: AI Defense and PC Center navigation rails scroll independently when the window or work area is short; content panes keep vertical scrolling and disable horizontal overflow.
- **Version consistency**: main window, AI Defense, PC Center, assembly metadata, build script and installer all identify 3.9.0.

## Product comparison and roadmap

See [BKAV_GAP_ANALYSIS_VI.md](BKAV_GAP_ANALYSIS_VI.md) for the Bkav Pro UI reference, published feature inventory, a capability-by-capability comparison with RED SHIELD 3.9.0, and a phased roadmap. The app's visible footer, assembly metadata and installer publisher display name identify **Nguyễn Anh Duy**; this descriptive attribution does not replace Authenticode signing.

## Unified desktop experience

RED SHIELD 3.8 gives the scan task a deliberate visual order: choose a scan scope at the left, use the single red QUÉT/DỪNG action at the right, and read only the live status needed to understand the current task. The custom path list is revealed only for custom scans. The idle screen no longer reserves space for an empty list or exposes technical result codes as primary content. Header shortcuts and the five-item lower navigation are aligned to a compact grid. The redesign studies Bkav's publicly documented scan hierarchy while retaining RED SHIELD's independent branding, colors, wording, assets and Microsoft Defender engine.

## Macro scanning and cleaning scope

The Office engine inspects Office Open XML package structure for VBA, Excel 4.0/XLM macro sheets, ActiveX, OLE, signatures and external links. This is structural triage, not VBA malware signature analysis or proof that a macro is malicious. Microsoft Defender performs the malware scan. Creating a no-macro copy removes supported VBA/ActiveX/Custom UI components from supported OOXML packages, keeps the original file unchanged, and may remove legitimate functionality; XLM, XLSB and unsupported legacy/OLE cases are not rewritten.

## Publisher identity and Authenticode signing

The `AppPublisher` field in Inno Setup is display metadata only; it does not make Windows trust an installer. To show an authenticated publisher in the Windows UAC prompt, the release must be signed with a valid Code Signing certificate whose chain is trusted by the target Windows device.

Configure these repository-level GitHub Actions secrets under **Settings → Secrets and variables → Actions**:
- `RED_SHIELD_SIGNING_CERT_BASE64` — Base64 content of the genuine CA-issued PFX file.
- `RED_SHIELD_SIGNING_CERT_PASSWORD` — the PFX password.

When a valid CA-issued Code Signing PFX is configured, the pipeline checks its validity and Code Signing EKU, signs the application executables and Setup, and verifies each signature. The PFX and password are not stored in the repository. If no certificate is configured, CI still publishes the Setup and Portable packages as **unsigned**, and the release notes explicitly warn that Windows may display `Unknown Publisher`; the publisher identity is not cryptographically verified. This unsigned release path is intentional and does not imply that Windows trusts the publisher. A trusted Authenticode signature identifies the publisher; it does not replace malware scanning or guarantee that all SmartScreen reputation warnings disappear.

## Detection and score scope

The AI Risk Engine is an explainable heuristic triage scorer, not a trained neural-network malware classifier. It does not prove a file malicious or clean. Microsoft Defender remains the antivirus engine for full-content malware scanning and remediation.

PC Health is an explainable checklist, not a CPU/GPU performance benchmark or a certification that the device is malware-free. App Usage only records foreground processes while RED SHIELD is running; it is not a parental-control service or an always-on Windows service.

Safe Cache Cleanup uses an allowlist and preview-first deletion. It intentionally skips recent/locked files and reparse points; some cache may remain. No automated cleaner can promise zero impact for every third-party app, so the user sees and confirms the preview before deletion.

## Build

Push to main or run **Actions → Build RED SHIELD 3.9.0 Refined Red Security UI Windows x64**. Windows CI reconstructs and verifies the source bundle, builds the WPF app and installer, and runs AI, PC Center, PDF, install/startup and compatibility smoke tests.

Vietnamese guides: BUILD_GUIDE_VI.md, AI_DEFENSE_GUIDE_VI.md and PC_CENTER_GUIDE_VI.md.
