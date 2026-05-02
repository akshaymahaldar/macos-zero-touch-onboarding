# Jamf Pro Onboarding Policy Stack Reference

> Defines the complete set of Jamf Pro policies deployed during zero-touch onboarding. Each policy maps to a custom trigger called by `zero_touch_setup.sh`.

---

## Policy Execution Order

Policies are triggered sequentially by `zero_touch_setup.sh` during Step 8. Order matters — core tools install before productivity apps.

```
Enrolment Complete
       │
       ▼
zero_touch_setup.sh (Steps 1–7: system config)
       │
       ▼
install-google-chrome    ← Browser first (required for web-based SSO)
install-slack            ← Communication
install-zoom             ← Video conferencing
install-1password        ← Password manager (install early for SSO setup)
install-microsoft-office ← Productivity suite
apply-security-profile   ← Final security configuration profile push
enable-filevault         ← Encryption (last — ensures OS is stable first)
configure-screensaver    ← Screen lock policy
       │
       ▼
zero_touch_setup.sh (Steps 9–10: hardening + completion)
       │
       ▼
Device Ready for End User
```

---

## Policy Configuration Reference

### Policy 1 — Install Google Chrome

| Field | Value |
|-------|-------|
| Display Name | `ZT - Install Google Chrome` |
| Category | `Zero-Touch Onboarding` |
| Trigger | `install-google-chrome` (Custom) |
| Execution Frequency | Once per computer |
| Package | Google Chrome PKG (uploaded to Jamf distribution point) |
| Scope | All Computers |

---

### Policy 2 — Install Slack

| Field | Value |
|-------|-------|
| Display Name | `ZT - Install Slack` |
| Trigger | `install-slack` (Custom) |
| Execution Frequency | Once per computer |
| Package | Slack PKG |
| Scope | All Computers |

---

### Policy 3 — Install Zoom

| Field | Value |
|-------|-------|
| Display Name | `ZT - Install Zoom` |
| Trigger | `install-zoom` (Custom) |
| Execution Frequency | Once per computer |
| Package | Zoom PKG |
| Scope | All Computers |

---

### Policy 4 — Install 1Password

| Field | Value |
|-------|-------|
| Display Name | `ZT - Install 1Password` |
| Trigger | `install-1password` (Custom) |
| Execution Frequency | Once per computer |
| Package | 1Password PKG |
| Scope | All Computers |

---

### Policy 5 — Install Microsoft Office

| Field | Value |
|-------|-------|
| Display Name | `ZT - Install Microsoft Office` |
| Trigger | `install-microsoft-office` (Custom) |
| Execution Frequency | Once per computer |
| Package | Microsoft Office PKG (BusinessPro suite) |
| Scope | All Computers |
| Note | Licence activation handled via Microsoft Intune or O365 portal |

---

### Policy 6 — Apply Security Configuration Profile

| Field | Value |
|-------|-------|
| Display Name | `ZT - Apply Security Profile` |
| Trigger | `apply-security-profile` (Custom) |
| Execution Frequency | Once per computer |
| Payload | Configuration Profile: Security & Privacy Baseline |
| Scope | All Computers |

**Profile Payloads Included:**

| Payload | Setting |
|---------|---------|
| Gatekeeper | Allow apps from App Store and identified developers |
| Firewall | Enabled, stealth mode on |
| FileVault | Defer enablement to next login, escrow key to Jamf |
| Passcode | Minimum 12 characters, complexity required |
| Screen Saver | Lock after 5 minutes, password required immediately |
| Privacy Preferences | Pre-approve IT management tools |

---

### Policy 7 — Enable FileVault

| Field | Value |
|-------|-------|
| Display Name | `ZT - Enable FileVault` |
| Trigger | `enable-filevault` (Custom) |
| Execution Frequency | Once per computer |
| Disk Encryption | Institutional recovery key escrowed to Jamf |
| Defer enablement | At next login |
| Scope | All Computers |

---

### Policy 8 — Configure Screen Saver

| Field | Value |
|-------|-------|
| Display Name | `ZT - Configure Screen Saver` |
| Trigger | `configure-screensaver` (Custom) |
| Execution Frequency | Once per computer |
| Script | Sets idle time to 300 seconds (5 minutes) |
| Scope | All Computers |

---

## Smart Groups for Onboarding Monitoring

Create these Smart Groups in Jamf Pro to track onboarding status across the fleet:

### Group 1 — Devices Pending Onboarding
```
Criteria:
  File Exists: /Library/Scripts/.onboarding_complete | is not | true
  AND
  Last Enrolment: less than 7 days ago
```

### Group 2 — Devices Onboarding Complete
```
Criteria:
  File Exists: /Library/Scripts/.onboarding_complete | is | true
```

### Group 3 — Devices Missing FileVault
```
Criteria:
  FileVault 2 Status | is not | Encrypted
  AND
  Last Enrolment: less than 30 days ago
```

---

## Maintenance and Updates

| Action | Frequency |
|--------|-----------|
| Update software packages in distribution point | On each new version release |
| Review and test PreStage Enrolment | Quarterly |
| Update onboarding script version in Jamf | On each script revision |
| Audit Smart Group membership | Weekly during high-growth periods |
| Review skipped Setup Assistant screens for compliance | Annually |

---

> **Author:** Akshay Mahaldar — System Operations Engineer
