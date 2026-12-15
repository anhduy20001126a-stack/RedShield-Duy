# RED SHIELD 3.7 – Refined Red Security UI

**Tác giả: Nguyễn Anh Duy**

RED SHIELD is a Windows x64 security and PC-care workspace combining Microsoft Defender with explainable local file triage, a compact PC Center, hardware inventory, an explainable health checklist, foreground-app time tracking and daily reminder limits, preview-first cache cleanup, user-confirmed quarantine, Vietnamese guidance, offline licensing and verified software updates.

## What's new in 3.7
- **Scan-first home screen**: a clean two-pane layout with scan scope selection on the left and one prominent red QUÉT/DỪNG action on the right. The page no longer crowds the first screen with separate result/history panels.
- **Three explicit scan modes**: Quét nhanh, Toàn bộ máy and Chọn tệp hoặc thư mục. Adding a file or folder automatically selects the custom mode; the main QUÉT button launches the selected mode.
- **Dedicated scan status**: elapsed time, current scan message, progress, requested scope, Defender result code and remediation-policy note remain visible without fabricated file/threat counters.
- **Five-item navigation**: Quét, Nâng cao, Nhật ký, Bản quyền and Trợ giúp. Scan results and recent scan history are grouped under Nhật ký.
- **RED visual system**: restrained gray masthead and bottom navigation, white work area, narrow neutral borders, compact Segoe UI hierarchy and RED SHIELD red for active and primary actions.
- **Advanced tools**: Office/Macro, Windows Security, Quarantine, AI Defense, PC Center and Dashboard are grouped into a two-column tool workspace.
- **Publisher status**: Authenticode signing remains optional. When no CA-issued certificate is configured, release notes clearly state that the packages are unsigned and Windows may display Unknown Publisher.
- **Retained services**: Defender scanning, Office structural analysis, heuristic triage, PC diagnostics, usage accounting, safe cache cleanup, quarantine, reporting, licensing and update checks remain integrated.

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

## Refined desktop experience

RED SHIELD 3.7 is arranged around the scan task rather than a dashboard of oversized cards. The home screen presents three scan scopes, a compact custom target list, a single red circular scan action and a readable status panel. Scan results and scan history live in the Nhật ký workspace. The five-item bottom navigation remains visible across the main window. The layout studies publicly available Bkav scan-screen patterns—clear scan-scope choices, one primary action and a stable lower navigation bar—while retaining RED SHIELD's own red/white/gray palette, wording, code, assets and Microsoft Defender engine. The previously supplied BkavPro.exe is an online setup bootstrapper rather than the complete desktop client, so the public screenshots and product guidance are the available visual reference for the full Bkav interface.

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

Push to main or run **Actions → Build RED SHIELD 3.7.0 Refined Red Security UI Windows x64**. Windows CI reconstructs and verifies the source bundle, builds the WPF app and installer, and runs AI, PC Center, PDF, install/startup and compatibility smoke tests.

Vietnamese guides: BUILD_GUIDE_VI.md, AI_DEFENSE_GUIDE_VI.md and PC_CENTER_GUIDE_VI.md.
