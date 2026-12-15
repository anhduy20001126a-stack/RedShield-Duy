# KHÁNG SINH VIRUS 4.0.0 — Digital Immunity

**Tác giả: Nguyễn Anh Duy**

KHÁNG SINH VIRUS is a Windows x64 security and PC-care workspace. Version 4.0 introduces a unified navy, teal and cyan visual identity, replacing the previous red brand accent while retaining the established protection workflows.

## 4.0 — Digital Immunity redesign

- **New product identity:** KHÁNG SINH VIRUS, with the Vietnamese descriptor “Lá chắn miễn dịch số”.
- **Unified visual system:** deep navy navigation, teal primary actions, cyan highlights, soft cloud-gray surfaces and restrained interaction feedback. Red is no longer used as the brand accent.
- **Consistent workspaces:** the main scan dashboard, AI Defense and PC Center share the new brand identity and palette.
- **Installer and metadata:** product display name, assembly metadata, setup display name, package filenames and release title identify KHÁNG SINH VIRUS 4.0.0. The stable installer AppId is retained so existing installations can upgrade.
- **Existing protection workflows remain:** Microsoft Defender scanning and remediation, Windows Security posture, Office/Macro checks, Quarantine, AI Defense and PC Center.
- **Publisher status remains transparent:** unless a CA-issued Code Signing certificate is configured, Setup and Portable packages remain unsigned and Windows may display Unknown Publisher.

## Existing capabilities and scope

- **Microsoft Defender scanning:** quick, full and custom-target scans are performed by Microsoft Defender. Defender remediation follows Windows policy.
- **Windows Security Center:** reads Defender, real-time protection, Firewall, signature, Controlled Folder Access and Tamper Protection status. It does not silently change Windows security policy.
- **Office/Macro:** inspects Office Open XML structure for VBA, Excel 4.0/XLM macro sheets, ActiveX, OLE, signatures and external links. This is structural triage, not proof that a macro is malicious. Microsoft Defender performs the malware scan.
- **AI Defense:** explainable local file triage and monitoring; heuristic results are not a trained neural-network malware classifier and do not prove a file clean or malicious. Deep scanning is delegated to Microsoft Defender.
- **PC Center:** hardware inventory, explainable health checklist, foreground-app usage while the workspace is running, preview-first cache cleanup and a Vietnamese guide.
- **Safe Cache Cleanup:** uses an allowlist and previews candidates before user-confirmed deletion. It does not target documents, Downloads, cookies, browser history, passwords or profile data.
- **Quarantine and reporting:** existing user-confirmed quarantine and report workflows are retained.

## Build and release

Push to main or run Actions → Build KHÁNG SINH VIRUS 4.0.0 Digital Immunity Windows x64. Windows CI reconstructs and verifies the source bundle, builds the WPF application and installer, then runs UI validation and compatibility smoke tests.

The release packages include SHA-256 sidecar files. Passing CI is not an independent malware certification. Microsoft Defender remains the primary malware-scanning engine.

## Publisher identity and Authenticode

AppPublisher=Nguyễn Anh Duy is installer display metadata; it does not make Windows trust the installer. A trusted publisher indication requires a valid CA-issued Code Signing certificate whose trust chain is accepted by the target Windows device.

Configure these repository-level GitHub Actions secrets under Settings → Secrets and variables → Actions:
- RED_SHIELD_SIGNING_CERT_BASE64 — Base64 content of the genuine CA-issued PFX file.
- RED_SHIELD_SIGNING_CERT_PASSWORD — the PFX password.

Without a valid certificate, packages are intentionally published unsigned and Windows may display Unknown Publisher. The release pipeline reports this status transparently.
