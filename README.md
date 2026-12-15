# RED SHIELD 3.5 – BKAV-inspired Security & Macro Protection

**Tác giả: Nguyễn Anh Duy**

RED SHIELD is a Windows x64 security and PC-care workspace combining Microsoft Defender with explainable local file triage, a compact PC Center, hardware inventory, an explainable health checklist, foreground-app time tracking and daily reminder limits, preview-first cache cleanup, user-confirmed quarantine, Vietnamese guidance, offline licensing and verified software updates.

## What's new in 3.5
- **Unified desktop shell**: the AI Defense Center uses the same Vietnamese light design language as the main dashboard and PC Center, with a dedicated navigation rail instead of theme-dependent tabs.
- **PC Center refinement**: compact device overview, visible hardware identity, a persistent refresh action, clearer information hierarchy and interactive action cards.
- **Shared controls**: consistent typography, cards, input fields, lists, progress bars and tooltips across WPF surfaces.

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

## BKAV-inspired desktop experience

RED SHIELD 3.5 adopts the interaction pattern of a gray title bar, white work area, large orange scan action and dark bottom navigation. It keeps RED SHIELD's own name, assets, implementation and service engines; no Bkav binaries, logos, signatures or proprietary code are copied. The main workspace routes Dashboard, Scan, Office/Macro, Quarantine and Activity through the bottom navigation. AI Defense and PC Center use a matching gray/orange palette.

## Macro scanning and cleaning scope

The Office engine inspects Office Open XML package structure for VBA, Excel 4.0/XLM macro sheets, ActiveX, OLE, signatures and external links. This is structural triage, not VBA malware signature analysis or proof that a macro is malicious. Microsoft Defender performs the malware scan. Creating a no-macro copy removes supported VBA/ActiveX/Custom UI components from supported OOXML packages, keeps the original file unchanged, and may remove legitimate functionality; XLM, XLSB and unsupported legacy/OLE cases are not rewritten.

## Detection and score scope

The AI Risk Engine is an explainable heuristic triage scorer, not a trained neural-network malware classifier. It does not prove a file malicious or clean. Microsoft Defender remains the antivirus engine for full-content malware scanning and remediation.

PC Health is an explainable checklist, not a CPU/GPU performance benchmark or a certification that the device is malware-free. App Usage only records foreground processes while RED SHIELD is running; it is not a parental-control service or an always-on Windows service.

Safe Cache Cleanup uses an allowlist and preview-first deletion. It intentionally skips recent/locked files and reparse points; some cache may remain. No automated cleaner can promise zero impact for every third-party app, so the user sees and confirms the preview before deletion.

## Build

Push to main or run **Actions → Build RED SHIELD 3.5.0 BKAV-inspired UI Windows x64**. Windows CI reconstructs and verifies the source bundle, builds the WPF app and installer, and runs AI, PC Center, PDF, install/startup and compatibility smoke tests.

Vietnamese guides: BUILD_GUIDE_VI.md, AI_DEFENSE_GUIDE_VI.md and PC_CENTER_GUIDE_VI.md.
