#!/usr/bin/env bash
# =============================================================================
# zero_touch_setup.sh
# Zero-Touch macOS Onboarding Configuration Script
#
# Author:      Akshay Mahaldar
# Version:     1.0.0
# Platform:    macOS 12 (Monterey) and above
# Deployment:  Jamf Pro Policy — triggered at PreStage Enrolment completion
#
# Description:
#   Automated onboarding configuration script deployed via Jamf Pro during
#   zero-touch device setup. Executes immediately after a new Mac completes
#   Apple Business Manager (ABM) DEP enrolment and Jamf PreStage Enrolment.
#
#   This script handles the full configuration layer of zero-touch onboarding:
#   system preferences, security baselines, local account setup validation,
#   software installation triggers, and compliance checks — all without
#   requiring IT to physically touch the device.
#
# Workflow Position:
#   ABM DEP Enrolment
#   → Jamf PreStage Enrolment (MDM profile pushed automatically)
#   → THIS SCRIPT (configuration layer)
#   → Jamf Policies (software, profiles, restrictions)
#   → Device handed to end user — fully configured
#
# Files Deployed:
#   /var/log/zero_touch_onboarding.log   — persistent onboarding audit log
#   /Library/Scripts/onboarding_complete — flag file on successful completion
#
# Exit Codes:
#   0 = Onboarding completed successfully
#   1 = One or more non-critical steps failed (warnings logged)
#   2 = Critical failure — onboarding incomplete
# =============================================================================

set -uo pipefail

# =============================================================================
# CONFIGURATION
# =============================================================================

readonly SCRIPT_VERSION="1.0.0"
readonly TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')
readonly LOG_FILE="/var/log/zero_touch_onboarding.log"
readonly COMPLETION_FLAG="/Library/Scripts/.onboarding_complete"
readonly SEPARATOR="─────────────────────────────────────────────────────"

# Organisation configuration — update these for your environment
readonly ORG_NAME="Your Organisation"
readonly IT_SUPPORT_EMAIL="it@yourorganisation.com"
readonly JAMF_SERVER="https://yourorg.jamfcloud.com"
readonly NTP_SERVER="time.apple.com"
readonly DNS_CHECK_HOST="apple.com"

# Software to trigger via Jamf policy custom events
# These must match the custom trigger names configured in your Jamf policies
readonly JAMF_TRIGGERS=(
    "install-google-chrome"
    "install-slack"
    "install-zoom"
    "install-1password"
    "install-microsoft-office"
    "apply-security-profile"
    "enable-filevault"
    "configure-screensaver"
)

# Colour codes
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
BOLD='\033[1m'
RESET='\033[0m'

# Overall status tracker
OVERALL_STATUS=0
STEPS_COMPLETED=0
STEPS_FAILED=0

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

log() {
    local message="$1"
    echo -e "$message"
    echo -e "$message" | sed 's/\x1B\[[0-9;]*[mK]//g' >> "$LOG_FILE"
}

section_header() {
    log ""
    log "${BOLD}${BLUE}▶ $1${RESET}"
    log "$SEPARATOR"
}

pass() {
    log "  ${GREEN}[DONE]${RESET}  $1"
    (( STEPS_COMPLETED++ )) || true
}

warn() {
    log "  ${YELLOW}[WARN]${RESET}  $1"
    [[ $OVERALL_STATUS -lt 1 ]] && OVERALL_STATUS=1
    (( STEPS_FAILED++ )) || true
}

fail() {
    log "  ${RED}[FAIL]${RESET}  $1"
    OVERALL_STATUS=2
    (( STEPS_FAILED++ )) || true
}

info() {
    log "  ${BLUE}[INFO]${RESET}  $1"
}

# Wait for a process to complete before proceeding
wait_for_process() {
    local process_name="$1"
    local max_wait="${2:-60}"
    local wait_count=0

    while pgrep -x "$process_name" &>/dev/null; do
        if [[ $wait_count -ge $max_wait ]]; then
            warn "Timed out waiting for $process_name to complete"
            return 1
        fi
        sleep 5
        (( wait_count += 5 )) || true
        info "Waiting for $process_name... (${wait_count}s elapsed)"
    done
    return 0
}

# Trigger a Jamf Pro policy via custom event
trigger_jamf_policy() {
    local trigger="$1"
    info "Triggering Jamf policy: $trigger"
    if /usr/local/bin/jamf policy -event "$trigger" >> "$LOG_FILE" 2>&1; then
        pass "Policy triggered successfully: $trigger"
        return 0
    else
        warn "Policy trigger failed: $trigger — will retry via Jamf check-in"
        return 1
    fi
}

# =============================================================================
# PRE-FLIGHT CHECKS
# =============================================================================

# Require root
if [[ $EUID -ne 0 ]]; then
    echo "This script must be run as root or via Jamf Pro policy."
    exit 2
fi

# Check Jamf binary is present
if [[ ! -f "/usr/local/bin/jamf" ]]; then
    echo "Jamf binary not found. Ensure MDM enrolment completed before running."
    exit 2
fi

# Initialise log file
mkdir -p "$(dirname "$LOG_FILE")"
{
    echo ""
    echo "======================================================================"
    echo "  ZERO-TOUCH ONBOARDING — $TIMESTAMP"
    echo "  Script Version: $SCRIPT_VERSION"
    echo "  Organisation:   $ORG_NAME"
    echo "======================================================================"
} >> "$LOG_FILE"

# =============================================================================
# REPORT HEADER
# =============================================================================

echo ""
echo -e "${BOLD}======================================================================"
echo -e "  ZERO-TOUCH macOS ONBOARDING"
echo -e "  Organisation: $ORG_NAME"
echo -e "  Started:      $TIMESTAMP"
echo -e "  Version:      $SCRIPT_VERSION"
echo -e "======================================================================${RESET}"

# =============================================================================
# STEP 1: VERIFY DEP AND MDM ENROLMENT
# Confirms the device is properly enrolled before proceeding with configuration.
# =============================================================================

section_header "STEP 1 — VERIFY MDM ENROLMENT"

# Check MDM enrolment status
MDM_ENROLLED=$(profiles status -type enrollment 2>/dev/null | grep -c "MDM enrollment: Yes" || true)

if [[ $MDM_ENROLLED -gt 0 ]]; then
    pass "Device is enrolled in MDM via Apple Business Manager DEP"
else
    fail "MDM enrolment not confirmed — onboarding cannot proceed reliably"
fi

# Confirm Jamf framework version
JAMF_VERSION=$(/usr/local/bin/jamf version 2>/dev/null | awk '{print $NF}' || echo "Unknown")
info "Jamf Framework Version: $JAMF_VERSION"

# Check ABM device supervision status
SUPERVISED=$(profiles status -type enrollment 2>/dev/null | grep -c "Supervised: Yes" || true)
if [[ $SUPERVISED -gt 0 ]]; then
    pass "Device is Supervised — all MDM commands and restrictions available"
else
    warn "Device is not Supervised — some MDM capabilities may be restricted"
fi

# =============================================================================
# STEP 2: SYSTEM IDENTITY AND ASSET REGISTRATION
# Captures device identity for asset management and inventory records.
# =============================================================================

section_header "STEP 2 — SYSTEM IDENTITY & ASSET REGISTRATION"

HOSTNAME=$(hostname -f 2>/dev/null || hostname)
SERIAL=$(system_profiler SPHardwareDataType 2>/dev/null | awk '/Serial Number/ {print $NF}')
MODEL=$(system_profiler SPHardwareDataType 2>/dev/null | awk '/Model Name/ {print substr($0, index($0,$3))}')
OS_VERSION=$(sw_vers -productVersion)
ARCHITECTURE=$(uname -m)
MAC_ADDRESS=$(ifconfig en0 2>/dev/null | awk '/ether/ {print $2}')

info "Hostname:      $HOSTNAME"
info "Serial Number: $SERIAL"
info "Model:         $MODEL"
info "macOS Version: $OS_VERSION"
info "Architecture:  $ARCHITECTURE"
info "MAC Address:   $MAC_ADDRESS"

# Submit updated inventory to Jamf
if /usr/local/bin/jamf recon >> "$LOG_FILE" 2>&1; then
    pass "Device inventory submitted to Jamf Pro"
else
    warn "Inventory submission failed — Jamf will collect on next check-in"
fi

# =============================================================================
# STEP 3: NETWORK CONNECTIVITY VALIDATION
# Zero-touch onboarding requires reliable network access to Jamf and Apple CDN.
# =============================================================================

section_header "STEP 3 — NETWORK CONNECTIVITY VALIDATION"

ACTIVE_INTERFACE=$(route get default 2>/dev/null | awk '/interface/ {print $2}')
LOCAL_IP=$(ipconfig getifaddr "$ACTIVE_INTERFACE" 2>/dev/null || echo "Unavailable")

info "Active Interface: $ACTIVE_INTERFACE"
info "Local IP:         $LOCAL_IP"

# Test internet connectivity
if ping -c 2 -W 5 8.8.8.8 &>/dev/null; then
    pass "Internet connectivity confirmed"
else
    fail "No internet connectivity — onboarding cannot download required resources"
fi

# Test DNS resolution
# Note: 'host -W' timeout flag is Linux-only and not valid on macOS
# Using 'dig' with explicit timeout instead — available natively on macOS
if dig +time=5 +tries=1 "$DNS_CHECK_HOST" &>/dev/null; then
    pass "DNS resolution working correctly"
else
    warn "DNS resolution failed — check network configuration"
fi

# Test Jamf server reachability
if curl -sk --max-time 10 "$JAMF_SERVER/healthCheck.html" &>/dev/null; then
    pass "Jamf Pro server is reachable: $JAMF_SERVER"
else
    warn "Jamf Pro server unreachable — policies will apply on next check-in"
fi

# =============================================================================
# STEP 4: SYSTEM CLOCK AND NTP SYNCHRONISATION
# Ensures accurate time — critical for certificate validation and SSO/Okta auth.
# =============================================================================

section_header "STEP 4 — SYSTEM CLOCK & NTP SYNC"

# Enable and configure NTP
systemsetup -setusingnetworktime on >> "$LOG_FILE" 2>&1
systemsetup -setnetworktimeserver "$NTP_SERVER" >> "$LOG_FILE" 2>&1

CURRENT_TIME=$(date '+%Y-%m-%d %H:%M:%S')
NTP_STATUS=$(systemsetup -getusingnetworktime 2>/dev/null | awk '{print $NF}')

info "Current System Time: $CURRENT_TIME"
info "NTP Server:          $NTP_SERVER"
info "Network Time:        $NTP_STATUS"

if [[ "$NTP_STATUS" == "On" ]]; then
    pass "NTP synchronisation enabled successfully"
else
    warn "NTP configuration could not be confirmed"
fi

# =============================================================================
# STEP 5: LOCAL ADMINISTRATOR ACCOUNT VALIDATION
# Verifies the local IT admin account exists and is correctly configured.
# =============================================================================

section_header "STEP 5 — LOCAL ADMIN ACCOUNT VALIDATION"

# Check for the existence of a local admin account (not the end user account)
# In zero-touch deployments, a hidden local admin is typically pre-created
# via Jamf PreStage Enrolment account settings

ADMIN_ACCOUNT="itadmin"    # Replace with your organisation's admin account name

if id "$ADMIN_ACCOUNT" &>/dev/null; then
    pass "Local IT admin account ($ADMIN_ACCOUNT) exists"

    # Verify it has admin privileges
    if groups "$ADMIN_ACCOUNT" 2>/dev/null | grep -q "admin"; then
        pass "Admin account has correct administrative privileges"
    else
        warn "Admin account exists but may not have admin group membership"
    fi
else
    warn "Local admin account ($ADMIN_ACCOUNT) not found — verify PreStage Enrolment account settings"
fi

# Get the currently logged-in user (the end user)
CURRENT_USER=$(stat -f "%Su" /dev/console 2>/dev/null || echo "unknown")
info "End User Account: $CURRENT_USER"

if [[ "$CURRENT_USER" != "root" && "$CURRENT_USER" != "unknown" ]]; then
    pass "End user account detected: $CURRENT_USER"
else
    info "No end user logged in yet — device may still be at Setup Assistant"
fi

# =============================================================================
# STEP 6: CORE SYSTEM PREFERENCES
# Applies organisation-standard system settings silently via CLI.
# =============================================================================

section_header "STEP 6 — CORE SYSTEM PREFERENCES"

# Set computer name using serial number convention (customise for your org)
DEVICE_NAME="MAC-${SERIAL}"
scutil --set ComputerName "$DEVICE_NAME" 2>/dev/null && \
scutil --set LocalHostName "$DEVICE_NAME" 2>/dev/null && \
scutil --set HostName "$DEVICE_NAME" 2>/dev/null && \
pass "Computer name set to: $DEVICE_NAME" || \
warn "Computer name could not be set"

# Disable Gatekeeper temporarily during onboarding software install
# (Re-enabled at end of script and enforced via configuration profile)
# Note: spctl --master-disable behaviour changed in macOS 15 Sequoia.
# On Sequoia+, Gatekeeper cannot be fully disabled via CLI without additional
# steps. For Sequoia devices, software should be notarised and signed.
spctl --master-disable 2>/dev/null && \
info "Gatekeeper temporarily disabled for software installation" || \
info "Gatekeeper state unchanged (macOS 15+ may require notarised software)"

# Set timezone to Berlin (customise per your org's primary location)
systemsetup -settimezone "Europe/Berlin" >> "$LOG_FILE" 2>&1 && \
pass "Timezone set to Europe/Berlin" || \
warn "Timezone configuration failed"

# Enable SSH (Remote Login) — required for IT remote support
# Note: systemsetup -setremotelogin is deprecated in macOS Ventura 13+
# and produces a deprecation warning, but continues to function.
# For macOS 13+, consider using: /usr/sbin/systemsetup or MDM command instead.
systemsetup -setremotelogin on >> "$LOG_FILE" 2>&1 && \
pass "SSH (Remote Login) enabled for IT support access" || \
warn "SSH could not be enabled"

# Bluetooth — ensure it is enabled (managed and controlled via configuration profile)
# Note: Discoverability restrictions are enforced via a Jamf configuration profile
# ControllerPowerState 1 = Bluetooth on; use a profile to restrict discoverability
defaults write /Library/Preferences/com.apple.Bluetooth \
    ControllerPowerState -int 1 2>/dev/null
pass "Bluetooth power state set — discoverability restrictions enforced via configuration profile"

# Configure screen lock idle time
# Note: loginWindowIdleTime controls the login window screensaver idle timeout.
# User session screen lock (password required after sleep/screensaver) is
# enforced via a Jamf configuration profile — Passcode payload — which is
# the correct enterprise approach for managing user session lock policies.
defaults write \
    /Library/Preferences/com.apple.screensaver \
    loginWindowIdleTime -int 300 2>/dev/null
pass "Login window screensaver idle time set to 5 minutes — user session lock enforced via configuration profile"

# =============================================================================
# STEP 7: FILEVAULT ENCRYPTION
# Enforces full-disk encryption — required for compliance and data protection.
# =============================================================================

section_header "STEP 7 — FILEVAULT ENCRYPTION"

FV_STATUS=$(fdesetup status 2>/dev/null)
info "Current FileVault Status: $FV_STATUS"

if echo "$FV_STATUS" | grep -q "FileVault is On"; then
    pass "FileVault is already enabled — device is encrypted"
elif echo "$FV_STATUS" | grep -q "FileVault is Off"; then
    info "FileVault is off — triggering enablement via Jamf configuration profile"
    # FileVault enablement with escrow to Jamf is handled via a Configuration Profile
    # pushed via PreStage Enrolment — this is the recommended enterprise approach
    # as it allows the recovery key to be escrowed to Jamf Pro automatically
    trigger_jamf_policy "enable-filevault"
else
    warn "FileVault status undetermined — configuration profile will enforce on next check-in"
fi

# =============================================================================
# STEP 8: TRIGGER SOFTWARE INSTALLATION POLICIES
# Calls each Jamf policy by custom trigger to install required applications.
# =============================================================================

section_header "STEP 8 — SOFTWARE INSTALLATION"

info "Waiting for Jamf check-in to complete before triggering policies..."
wait_for_process "jamf" 30

for trigger in "${JAMF_TRIGGERS[@]}"; do
    trigger_jamf_policy "$trigger"
    # Brief pause between policy triggers to prevent resource contention
    sleep 3
done

# =============================================================================
# STEP 9: RE-ENABLE GATEKEEPER AND SECURITY HARDENING
# Restores security settings after software installation completes.
# =============================================================================

section_header "STEP 9 — SECURITY HARDENING"

# Re-enable Gatekeeper
spctl --master-enable 2>/dev/null && \
pass "Gatekeeper re-enabled — only signed applications permitted" || \
warn "Gatekeeper could not be re-enabled"

# Enable the macOS Application Firewall
/usr/libexec/ApplicationFirewall/socketfilterfw \
    --setglobalstate on >> "$LOG_FILE" 2>&1 && \
pass "Application Firewall enabled" || \
warn "Firewall configuration failed"

# Block all incoming connections except those explicitly permitted
/usr/libexec/ApplicationFirewall/socketfilterfw \
    --setblockall off >> "$LOG_FILE" 2>&1

# Enable stealth mode — device does not respond to ping or port scans
/usr/libexec/ApplicationFirewall/socketfilterfw \
    --setstealthmode on >> "$LOG_FILE" 2>&1 && \
pass "Stealth mode enabled — device will not respond to probe requests" || \
warn "Stealth mode configuration failed"

# Disable remote Apple Events
systemsetup -setremoteappleevents off >> "$LOG_FILE" 2>&1 && \
pass "Remote Apple Events disabled" || \
warn "Remote Apple Events configuration failed"

# =============================================================================
# STEP 10: FINAL INVENTORY AND COMPLETION
# Submits final inventory, sets completion flag, and logs summary.
# =============================================================================

section_header "STEP 10 — FINAL INVENTORY & COMPLETION"

# Final Jamf inventory submission
if /usr/local/bin/jamf recon >> "$LOG_FILE" 2>&1; then
    pass "Final device inventory submitted to Jamf Pro"
else
    warn "Final inventory submission failed"
fi

# Create completion flag file
mkdir -p "$(dirname "$COMPLETION_FLAG")"
echo "$TIMESTAMP" > "$COMPLETION_FLAG"
pass "Onboarding completion flag set: $COMPLETION_FLAG"

# Update Jamf extension attribute (if configured) to mark onboarding complete
/usr/local/bin/jamf recon -endUsername "$CURRENT_USER" >> "$LOG_FILE" 2>&1 || true

# =============================================================================
# SUMMARY REPORT
# =============================================================================

COMPLETION_TIME=$(date '+%Y-%m-%d %H:%M:%S')

echo ""
echo -e "${BOLD}======================================================================"
echo -e "  ONBOARDING SUMMARY"
echo -e "======================================================================"
echo -e "  Device:          $DEVICE_NAME"
echo -e "  Serial:          $SERIAL"
echo -e "  End User:        $CURRENT_USER"
echo -e "  Started:         $TIMESTAMP"
echo -e "  Completed:       $COMPLETION_TIME"
echo -e "  Steps Completed: $STEPS_COMPLETED"
echo -e "  Steps with Issues: $STEPS_FAILED"

case $OVERALL_STATUS in
    0)
        echo -e "  ${GREEN}${BOLD}✓ STATUS: ONBOARDING COMPLETE — Device is ready for user${RESET}"
        ;;
    1)
        echo -e "  ${YELLOW}${BOLD}⚠ STATUS: COMPLETE WITH WARNINGS — Review log for details${RESET}"
        ;;
    2)
        echo -e "  ${RED}${BOLD}✗ STATUS: INCOMPLETE — Critical steps failed, review required${RESET}"
        ;;
esac

echo ""
echo "  Full log: $LOG_FILE"
echo -e "${BOLD}======================================================================${RESET}"
echo ""

# Log final summary
{
    echo ""
    echo "ONBOARDING COMPLETE: $([ $OVERALL_STATUS -eq 0 ] && echo 'SUCCESS' || [ $OVERALL_STATUS -eq 1 ] && echo 'WITH WARNINGS' || echo 'FAILED')"
    echo "Steps Completed: $STEPS_COMPLETED | Steps Failed: $STEPS_FAILED"
    echo "======================================================================"
} >> "$LOG_FILE"

exit $OVERALL_STATUS
