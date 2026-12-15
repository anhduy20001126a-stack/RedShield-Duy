# KHÁNG SINH VIRUS 4.1.0 — Premium Digital Immunity

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS is a Windows x64 security and PC-care workspace. Version 4.1 is a substantial redesign of the **actual WPF application interface**, not a static concept screen.

## 4.1 — Premium WPF redesign

- **New application shell:** a full-height navy sidebar, dedicated vertical navigation, a compact white title bar, a spacious workspace and a restrained footer.
- **Main dashboard:** a shield-led Digital Immunity hero, clear status cards, quick access to protection tools, live task progress and recent activity.
- **Scan workspace:** a redesigned security hero, prominent scan action, three scan modes, conditional custom-target picker, progress feedback and result summary.
- **Consistent secondary workspaces:** AI Defense and PC Center share the same navy, teal and cyan visual language, updated card surfaces and softer geometry.
- **New product shield:** the in-app shield mark is drawn as native WPF vector artwork in a coordinated navy/teal identity. The existing executable icon resource is retained. Brand red has been removed.
- **Function-preserving layout work:** existing page names, event handlers, license gate, scan actions, Microsoft Defender integration, Office/Macro, Windows Security, Quarantine, Activity, AI Defense and PC Center services remain wired to their existing workflows.
- **Window sizing:** the main interface is designed for modern laptop/desktop work areas and adapts to smaller work areas using the existing window layout logic.

## Existing capabilities and scope

- **Microsoft Defender scanning:** quick, full and custom-target scans are performed by Microsoft Defender. Defender remediation follows Windows policy.
- **Windows Security Center:** reads Defender, real-time protection, Firewall, signature, Controlled Folder Access and Tamper Protection status. It does not silently change Windows security policy.
- **Office/Macro:** inspects Office Open XML structure for VBA, Excel 4.0/XLM macro sheets, ActiveX, OLE, signatures and external links. This is structural triage, not proof that a macro is malicious. Microsoft Defender performs the malware scan.
- **AI Defense:** explainable local file triage and monitoring; heuristic results are not a trained neural-network malware classifier and do not prove a file clean or malicious. Deep scanning is delegated to Microsoft Defender.
- **PC Center:** hardware inventory, explainable health checklist, foreground-app usage while the workspace is running, preview-first cache cleanup and a Vietnamese guide.
- **Safe Cache Cleanup:** uses an allowlist and previews candidates before user-confirmed deletion. It does not target documents, Downloads, cookies, browser history, passwords or profile data.
- **Quarantine and reporting:** existing user-confirmed quarantine and report workflows are retained.

## Build and release

Push to main or run Actions → **Build KHÁNG SINH VIRUS 4.1.0 Premium WPF Redesign Windows x64**. Windows CI reconstructs and verifies the source bundle, applies the WPF redesign layer, builds the application and installer, runs UI validation and performs install/startup smoke tests. Compatibility jobs validate the installer on Windows Server 2022 and 2025.

The release packages include SHA-256 sidecar files. Passing CI is not an independent malware certification. Microsoft Defender remains the primary malware-scanning engine.

## Publisher identity and Authenticode

AppPublisher=Nguyễn Anh Duy is installer display metadata; it does not make Windows trust the installer. A trusted publisher indication requires a valid CA-issued Code Signing certificate whose trust chain is accepted by the target Windows device.

Configure these repository-level GitHub Actions secrets under Settings → Secrets and variables → Actions:
- RED_SHIELD_SIGNING_CERT_BASE64 — Base64 content of the genuine CA-issued PFX file.
- RED_SHIELD_SIGNING_CERT_PASSWORD — the PFX password.

Without a valid certificate, packages are intentionally published unsigned and Windows may display Unknown Publisher. The release pipeline reports this status transparently.
