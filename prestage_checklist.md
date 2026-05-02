# Jamf Pro PreStage Enrolment Configuration Checklist

> Reference guide for configuring a macOS PreStage Enrolment in Jamf Pro for zero-touch deployment. Complete all steps before assigning devices or shipping to end users.

---

## Overview

A PreStage Enrolment in Jamf Pro defines how macOS devices automatically enrol into MDM when first powered on. Combined with Apple Business Manager (ABM), it enables fully automated, zero-touch device deployment.

---

## Pre-Requisites

- [ ] Apple Business Manager account linked to Jamf Pro
  - Jamf Pro: Settings → Global Management → Device Enrolment Programme
- [ ] MDM server certificate valid and not expiring within 30 days
- [ ] Devices purchased through ABM-linked channel and visible in ABM

---

## Step 1 — Create the PreStage Enrolment

In Jamf Pro: **Computers → PreStage Enrolments → New**

### General Tab

| Setting | Recommended Value |
|---------|------------------|
| Display Name | `macOS Zero-Touch Onboarding v1.0` |
| MDM Server | Your Jamf Pro instance |
| Automatically assign new devices | ✅ Enabled |
| Allow MDM profile removal | ❌ Disabled (prevents users unenrolling) |
| Await Device Configuration | ✅ Enabled (holds Setup Assistant until Jamf completes) |

---

## Step 2 — Setup Assistant Options

Skip these screens to streamline the out-of-box experience:

| Screen | Skip? | Reason |
|--------|-------|--------|
| Appearance (Light/Dark) | ✅ Skip | Set via configuration profile |
| Accessibility | ❌ Show | Legal requirement to offer |
| Data & Privacy | ❌ Show | Legal requirement to show |
| Migration Assistant | ✅ Skip | Not needed for new devices |
| Apple ID sign-in | ✅ Skip | Managed Apple ID handled separately |
| Terms and Conditions | ❌ Show | Legal requirement |
| Express Language | ✅ Skip | Pre-set to English |
| Preferred Language | ✅ Skip | Pre-set |
| Diagnostics | ✅ Skip | Set via configuration profile |
| Display Tone | ✅ Skip | |
| iCloud Storage | ✅ Skip | Managed separately |
| FileVault | ✅ Skip | Enforced via Jamf configuration profile |
| iCloud Analytics | ✅ Skip | |
| Screen Time | ✅ Skip | Not applicable for corporate devices |
| Siri | ✅ Skip | Configured via profile |
| Choose Your Look | ✅ Skip | |

---

## Step 3 — Account Settings

Configure the local account created automatically at enrolment:

| Setting | Value |
|---------|-------|
| Create local administrator account | ✅ Enabled |
| Username | `itadmin` |
| Full Name | `IT Administrator` |
| Password | Set a strong password (store in your password manager) |
| Hide managed administrator account | ✅ Enabled (hidden from login screen) |
| Allow user to set full name | ✅ Enabled |
| Allow user to set account name | ✅ Enabled |

---

## Step 4 — Configuration Profiles to Attach

Attach these profiles to the PreStage Enrolment so they push at enrolment:

| Profile | Purpose |
|---------|---------|
| Security & Privacy Profile | Enforces FileVault, Gatekeeper, Firewall |
| Passcode Policy Profile | Screen lock requirements |
| Wi-Fi Profile | Corporate Wi-Fi configuration |
| Restrictions Profile | Disables iCloud backup, AirDrop to unmanaged devices |
| Login Window Profile | Configures login window appearance and behaviour |

---

## Step 5 — Assign Devices

**Option A — Automatic Assignment (Recommended)**
Enable "Automatically assign new devices" in General tab. All new devices appearing in ABM linked to your MDM server are automatically assigned.

**Option B — Manual Assignment**
In ABM: Devices → select device by serial → Edit → assign to your MDM server.
Then in Jamf PreStage: assign the serial number manually.

---

## Step 6 — Scope

| Setting | Value |
|---------|-------|
| All Devices | ✅ (or specific device group if multiple PreStages exist) |

---

## Post-Enrolment Verification Checklist

After a test device completes enrolment, verify:

- [ ] Device appears in Jamf Pro Computers inventory
- [ ] MDM profile installed (Settings → Privacy & Security → Profiles)
- [ ] Device shows as Supervised
- [ ] Local itadmin account exists and is hidden
- [ ] All attached configuration profiles are installed
- [ ] `zero_touch_setup.sh` ran and log exists at `/var/log/zero_touch_onboarding.log`
- [ ] Computer name set correctly (`MAC-{SERIAL}`)
- [ ] FileVault enabled with key escrowed to Jamf
- [ ] All required applications installed

---

## Troubleshooting Common Issues

| Issue | Likely Cause | Resolution |
|-------|-------------|------------|
| Device not receiving MDM profile | Not assigned in ABM | Assign device in ABM and re-image |
| Setup Assistant not skipping screens | PreStage not saved correctly | Review and re-save PreStage Enrolment |
| itadmin account not created | Account settings misconfigured | Check PreStage Account Settings tab |
| Script not running | Policy trigger not set correctly | Check policy trigger = Enrollment Complete |
| FileVault not enabling | Configuration profile not attached | Attach FileVault profile to PreStage |

---

> **Author:** Akshay Mahaldar — System Operations Engineer
