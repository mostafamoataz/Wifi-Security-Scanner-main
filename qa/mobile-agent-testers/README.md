# Mobile Agent Testers integration preparation
Upstream: https://github.com/pierridotite/mobile-agent-testers (MIT). This directory is preparation, not an installed runner.
Android only; Flutter; applicationId `com.example.android_wifi_scanner`; compileSdk 36, targetSdk 35, Java 17. Source branch `mobile-agent-testing`.

Before execution: review and pin upstream runner revision, review scripts and workflow permissions, configure isolated staging Firebase (including Google Services config), disable production analytics, and configure encrypted artifacts. User must run upstream setup.sh locally and configure model credentials securely; never commit credentials. Public Actions logs are public. Do not run until costs and staging setup are approved.

Initial run: select two Android personas from upstream personas.json (normal and permission-denying), iOS none, framework flutter, app_dir ., app_id as above. Use the customized AGENT_BRIEF.md in this directory after installing the runner. Build with flutter build apk --debug. Verify Android SDK 36 availability. No workflow is installed or dispatched yet.

Physical device lab required for network detection accuracy. Emulator runs cover UI and permission flows only unless network capabilities are independently verified. Collect encrypted reports with upstream scripts/collect.sh locally and corroborate findings.
