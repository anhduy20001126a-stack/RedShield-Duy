# RED SHIELD 3.0 AI Defense

**Tác giả: Nguyễn Anh Duy**

RED SHIELD is a Windows x64 security workspace that combines Microsoft Defender with an explainable local risk-analysis layer, process-location monitoring, a user-controlled quarantine, Vietnamese incident explanations, offline device-bound licensing, and verified software updates.

## What's new in 3.0

- **AI Defense Center**: a dedicated workspace for system posture, file analysis, process-location alerts, and a Vietnamese security assistant.
- **Local AI Risk Engine**: SHA-256, PE-header inspection, Authenticode chain checks, sample entropy, suspicious script indicators, and path context. Every score is accompanied by the signals that produced it.
- **Microsoft Defender audit**: selected-file scans use Defender in `-DisableRemediation` mode from the AI workspace, so the audit does not ask Defender to remediate automatically. The user can then inspect results and decide what to do.
- **Verified user quarantine**: quarantine requires explicit confirmation and verifies SHA-256 before moving the original; existing restore capability remains available.
- **Process watch**: while AI Defense Center is open, RED SHIELD checks for processes running from commonly abused user-writable locations and reports new observations.
- **Optional cloud assistant**: configure an OpenAI-compatible chat-completions endpoint and a model. The API key is protected with Windows DPAPI for the current Windows user. Cloud mode is opt-in; only the question and a shortened security summary are sent, not file contents or full paths.
- **3.0 release pipeline**: Windows installer, portable ZIP and SHA-256 sidecars are built by GitHub Actions.

## Important detection scope

The local risk engine is an **explainable heuristic scorer**, not a trained neural-network malware classifier. It is a triage and explanation layer, not proof that a file is malicious or safe. Microsoft Defender remains the antivirus engine for malware scanning and remediation. The AI layer never silently deletes files, disables Defender/Firewall/Tamper Protection, or executes a sample.

The process watcher is user-mode polling and only runs while the AI Defense Center is open. It is not a kernel driver, an always-on service, or a guaranteed real-time antivirus monitor. Defender's own real-time protection should remain enabled.

A trusted Authenticode signature is one positive signal, not a guarantee. Entropy, obfuscation strings, unsigned binaries, and user-writable file locations can also occur in legitimate software. Review evidence and Defender results before taking action.

## Build

Push to `main` or run **Actions → Build RED SHIELD 3.0 AI Defense Windows x64 → Run workflow**. GitHub-hosted Windows runners install Go, .NET 10 SDK and Inno Setup, reconstruct and verify the source bundle, build the WPF app and installer, run smoke tests, then publish the installer and portable package.

See `BUILD_GUIDE_VI.md` and `AI_DEFENSE_GUIDE_VI.md` for Vietnamese instructions.
