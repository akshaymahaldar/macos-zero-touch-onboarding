# 🚀 Zero-Touch macOS Onboarding Workflow

> A complete, automated zero-touch onboarding workflow for macOS using Apple Business Manager (ABM), Jamf Pro PreStage Enrolment, and automated configuration scripting. Built as a portfolio project to demonstrate enterprise-grade Mac deployment at scale.

---

## 📋 Table of Contents

- [The Problem](#the-problem)
- [The Solution](#the-solution)
- [Architecture Overview](#architecture-overview)
- [Workflow Stages](#workflow-stages)
- [What the Script Configures](#what-the-script-configures)
- [Prerequisites](#prerequisites)
- [Repository Structure](#repository-structure)
- [Installation & Usage](#installation--usage)
- [Sample Output](#sample-output)
- [Outcome](#outcome)
- [Skills Demonstrated](#skills-demonstrated)

---

## 🔴 The Problem

In organisations scaling their macOS fleet, traditional device setup is a bottleneck. The conventional process looks like this:

1. New Mac arrives at the office
2. IT unpacks it and connects to a network
3. IT manually installs apps, applies settings, creates accounts
4. IT ships or hands the device to the new employee
5. Repeat for every single device

**The problems this creates:**

- IT spends 3 to 4 hours per device on repetitive manual configuration
- Inconsistent setup — each device configured slightly differently
- New hires wait days for a working device
- Security settings vary across the fleet
- No audit trail of what was configured and when
- Does not scale beyond a certain team size

---

## ✅ The Solution

A fully automated zero-touch onboarding pipeline. A new Mac ships **directly from Apple to the employee's home or office.** The employee turns it on, connects to Wi-Fi, and the device configures itself automatically — installing apps, applying security settings, enrolling in MDM, and registering in the asset inventory.

**IT never physically touches the device.**

**Outcome (simulated):**

- Device provisioning time reduced from ~4 hours to under 20 minutes
- 100% consistent configuration across every enrolled device
- New hires receive a fully configured Mac on Day 1
- Complete audit log of every configuration step on every device
- Security baselines enforced automatically on every new device

---

## 🏗️ Architecture Overview

```
┌─────────────────────────────────────────────────────────────────┐
│                    ZERO-TOUCH ONBOARDING PIPELINE               │
└─────────────────────────────────────────────────────────────────┘

  ┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐
  │  Apple   │    │  Apple   │    │  Jamf    │    │  Device  │
  │  Order   │───▶│ Business │───▶│   Pro    │───▶│ Config   │
  │  Portal  │    │ Manager  │    │ PreStage │    │ Script   │
  └──────────┘    └──────────┘    └──────────┘    └──────────┘
       │               │               │               │
   Purchase        DEP assigns      MDM profile    Apps, prefs,
   device with     device to Jamf   pushed auto-   security &
   ABM linked      PreStage         matically on   compliance
   Apple ID        Enrolment        first boot     applied
```

**Components:**

| Component | Role |
|-----------|------|
| Apple Business Manager (ABM) | Registers devices for DEP; assigns to Jamf PreStage |
| Jamf Pro PreStage Enrolment | Automates MDM enrolment and account creation at Setup Assistant |
| Configuration Profiles | Enforce security settings, restrictions, and Wi-Fi/VPN config |
| `zero_touch_setup.sh` | Applies system preferences, triggers software installs, validates security |
| Jamf Policies | Deploy apps via custom trigger events called by the script |

---

## 🔄 Workflow Stages

### Stage 1 — Pre-Enrolment (ABM + Jamf Setup)
> Completed by IT before the device ever ships

- Device purchased through Apple Authorised Reseller or Apple.com with ABM linked
- ABM automatically assigns device serial number to Jamf PreStage Enrolment
- IT configures PreStage Enrolment in Jamf: account settings, skip Setup Assistant screens, MDM profile
- Jamf policies prepared with custom triggers for each required application

### Stage 2 — Device First Boot (Automated)
> The employee turns on the Mac for the first time

- Mac boots and connects to Wi-Fi at Setup Assistant
- Apple contacts ABM, identifies the device as managed
- ABM instructs the device to contact Jamf Pro
- Jamf pushes the MDM configuration profile automatically
- Setup Assistant skips pre-configured screens (language, iCloud, analytics, etc.)
- Local IT admin account created automatically via PreStage account settings

### Stage 3 — Configuration Script Execution (Automated)
> `zero_touch_setup.sh` runs via Jamf policy triggered at enrolment completion

The script executes 10 configuration steps:

```
Step 1  — Verify MDM enrolment and supervision status
Step 2  — Capture device identity and submit to Jamf inventory
Step 3  — Validate network connectivity to internet and Jamf server
Step 4  — Synchronise system clock via NTP (critical for SSO/Okta auth)
Step 5  — Validate local admin account exists and has correct privileges
Step 6  — Apply core system preferences (name, timezone, screen lock)
Step 7  — Enforce FileVault encryption with recovery key escrow to Jamf
Step 8  — Trigger Jamf policies to install required applications
Step 9  — Re-enable Gatekeeper and configure application firewall
Step 10 — Submit final inventory and set onboarding completion flag
```

### Stage 4 — Device Ready
> Device is fully configured — employee can begin work

- All required applications installed
- Security settings enforced
- Device registered in Jamf inventory with correct asset details
- FileVault encryption enabled with recovery key escrowed
- Onboarding audit log written to `/var/log/zero_touch_onboarding.log`

---

## ⚙️ What the Script Configures

| Setting | Value Applied |
|---------|--------------|
| Computer Name | `MAC-{SERIAL}` — consistent naming convention |
| Timezone | Europe/Berlin (configurable) |
| NTP Server | time.apple.com |
| FileVault | Enabled with recovery key escrowed to Jamf |
| Application Firewall | Enabled |
| Stealth Mode | Enabled — device does not respond to network probes |
| Gatekeeper | Enabled — only signed apps permitted post-install |
| Remote Apple Events | Disabled |
| Screen Lock | Login window idle timeout set to 5 minutes; user session lock enforced via configuration profile |
| SSH | Enabled for IT remote support |

---

## ✅ Prerequisites

**Jamf Pro environment:**
- Jamf Pro instance (cloud or on-premise)
- Apple Business Manager account linked to Jamf Pro
- PreStage Enrolment configured with account settings
- Jamf policies created with custom triggers matching `JAMF_TRIGGERS` in script

**Device requirements:**
- Mac purchased through ABM-linked channel (Apple or Authorised Reseller)
- macOS 12 (Monterey) or later
- Internet connectivity at first boot

**IT team requirements:**
- Devices must be assigned to PreStage Enrolment in ABM before shipping

---

## 📁 Repository Structure

```
macos-zero-touch-onboarding/
├── zero_touch_setup.sh        # Main onboarding configuration script
├── prestage_checklist.md      # Jamf PreStage Enrolment configuration guide
├── onboarding_policies.md     # Jamf policy stack reference
└── README.md                  # This file — full architecture and case study
```

---

## 🚀 Installation & Usage

### Deploy via Jamf Pro (Recommended)

```bash
# 1. Upload script to Jamf Pro
#    Settings → Computer Management → Scripts → New
#    Paste contents of zero_touch_setup.sh
#    Set Priority: After

# 2. Create a Jamf Policy
#    Computers → Policies → New
#    Trigger: Enrollment Complete
#    Execution Frequency: Once per computer
#    Add the script with Priority: After

# 3. Scope the policy to: All Computers
#    (PreStage Enrolment scope controls which devices enrol)
```

### Run manually for testing

```bash
# Clone the repository
git clone https://github.com/akshaymahaldar/macos-zero-touch-onboarding.git
cd macos-zero-touch-onboarding

# Make executable
chmod +x zero_touch_setup.sh

# Run as root (requires Jamf framework installed for full functionality)
sudo ./zero_touch_setup.sh
```

### View the onboarding log

```bash
cat /var/log/zero_touch_onboarding.log
```

---

## 📄 Sample Output

```
======================================================================
  ZERO-TOUCH macOS ONBOARDING
  Organisation: Acme Corp
  Started:      2025-04-28 09:00:12
  Version:      1.0.0
======================================================================

▶ STEP 1 — VERIFY MDM ENROLMENT
─────────────────────────────────────────────────────
  [DONE]  Device is enrolled in MDM via Apple Business Manager DEP
  [INFO]  Jamf Framework Version: 10.50.0
  [DONE]  Device is Supervised — all MDM commands and restrictions available

▶ STEP 2 — SYSTEM IDENTITY & ASSET REGISTRATION
─────────────────────────────────────────────────────
  [INFO]  Hostname:      MacBook-Pro-local
  [INFO]  Serial Number: XXXXXXXXXXX
  [INFO]  Model:         MacBook Pro (14-inch, 2023)
  [INFO]  macOS Version: 14.4.1
  [INFO]  Architecture:  arm64
  [INFO]  MAC Address:   a1:b2:c3:d4:e5:f6
  [DONE]  Device inventory submitted to Jamf Pro

▶ STEP 3 — NETWORK CONNECTIVITY VALIDATION
─────────────────────────────────────────────────────
  [DONE]  Internet connectivity confirmed
  [DONE]  DNS resolution working correctly
  [DONE]  Jamf Pro server is reachable

▶ STEP 4 — SYSTEM CLOCK & NTP SYNC
─────────────────────────────────────────────────────
  [INFO]  Current System Time: 2025-04-28 09:00:15
  [INFO]  NTP Server:          time.apple.com
  [DONE]  NTP synchronisation enabled successfully

▶ STEP 5 — LOCAL ADMIN ACCOUNT VALIDATION
─────────────────────────────────────────────────────
  [DONE]  Local IT admin account (itadmin) exists
  [DONE]  Admin account has correct administrative privileges
  [DONE]  End user account detected: john.smith

▶ STEP 6 — CORE SYSTEM PREFERENCES
─────────────────────────────────────────────────────
  [DONE]  Computer name set to: MAC-XXXXXXXXXXX
  [DONE]  Timezone set to Europe/Berlin
  [DONE]  SSH (Remote Login) enabled for IT support access
  [DONE]  Screen lock idle time set to 5 minutes

▶ STEP 7 — FILEVAULT ENCRYPTION
─────────────────────────────────────────────────────
  [INFO]  Current FileVault Status: FileVault is Off.
  [INFO]  Triggering enablement via Jamf configuration profile
  [DONE]  Policy triggered successfully: enable-filevault

▶ STEP 8 — SOFTWARE INSTALLATION
─────────────────────────────────────────────────────
  [DONE]  Policy triggered successfully: install-google-chrome
  [DONE]  Policy triggered successfully: install-slack
  [DONE]  Policy triggered successfully: install-zoom
  [DONE]  Policy triggered successfully: install-1password
  [DONE]  Policy triggered successfully: install-microsoft-office
  [DONE]  Policy triggered successfully: apply-security-profile

▶ STEP 9 — SECURITY HARDENING
─────────────────────────────────────────────────────
  [DONE]  Gatekeeper re-enabled — only signed applications permitted
  [DONE]  Application Firewall enabled
  [DONE]  Stealth mode enabled
  [DONE]  Remote Apple Events disabled

▶ STEP 10 — FINAL INVENTORY & COMPLETION
─────────────────────────────────────────────────────
  [DONE]  Final device inventory submitted to Jamf Pro
  [DONE]  Onboarding completion flag set

======================================================================
  ONBOARDING SUMMARY
======================================================================
  Device:            MAC-XXXXXXXXXXX
  Serial:            XXXXXXXXXXX
  End User:          john.smith
  Started:           2025-04-28 09:00:12
  Completed:         2025-04-28 09:18:44
  Steps Completed:   18
  Steps with Issues: 0
  ✓ STATUS: ONBOARDING COMPLETE — Device is ready for user
======================================================================
```

---

## 📈 Outcome

| Metric | Before | After |
|--------|--------|-------|
| Device setup time | ~4 hours manual | ~18 minutes automated |
| Configuration consistency | Variable per engineer | 100% identical every time |
| IT physical intervention required | Yes — every device | Zero |
| Audit trail | None | Full log per device |
| FileVault compliance on Day 1 | Inconsistent | 100% enforced |
| New hire wait time for device | 1 to 2 days | Device ready on arrival |

---

## 🧠 Skills Demonstrated

| Skill | Evidence |
|-------|---------|
| Jamf Pro | PreStage Enrolment, policy triggers, recon, script deployment |
| Apple Business Manager | DEP workflow, device assignment, supervision |
| Bash scripting | Functions, error handling, exit codes, process management |
| macOS system administration | `scutil`, `fdesetup`, `systemsetup`, `spctl`, `profiles` |
| Security hardening | FileVault, Gatekeeper, Firewall, stealth mode |
| IT Operations thinking | Lifecycle automation, audit logging, scalable provisioning |
| Documentation | Full architecture diagram, workflow stages, outcome metrics |

---

> **Note:** This is a portfolio project demonstrating zero-touch macOS onboarding architecture and Jamf Pro deployment expertise. Configuration values (org name, triggers, admin account) are placeholders to be replaced with environment-specific details.

---

**Author:** Akshay Mahaldar — System Operations Engineer | Berlin, Germany
**LinkedIn:** [linkedin.com/in/akshay-mahaldar](https://www.linkedin.com/in/akshay-mahaldar)
