packer {
  required_plugins {
    tart = {
      version = ">= 1.16.0"
      source  = "github.com/cirruslabs/tart"
    }
  }
}
// Mac Admins India x ManageEngine Endpoint Central workshop (12 Dec 2026)
// macOS Tahoe 26.6.2 base VM: no MDM profile or enrollment is created. Enroll in
// Endpoint Central during the workshop.
// HOST REQUIREMENT: the Mac running this build must be on macOS 26.6.2 or later.
// Run ./check-host.sh first.

# -------------------------
# Variables
# -------------------------

variable "vm_name" {
  type        = string
  default     = "tahoe-workshop-266"
  description = "Name of the virtual machine to create"
}

variable "ipsw_url" {
  type        = string
  default     = "https://updates.cdn-apple.com/2026SummerFCS/fullrestores/140-75212/A2A24B94-1FC1-45A3-93F7-C51B02AF1F4D/UniversalMac_26.6.2_25G83_Restore.ipsw"
  description = "URL to the macOS IPSW file"
}

variable "base_vm" {
  type        = string
  default     = ""
  description = "Name of an existing, never-booted macOS Tart VM to clone instead of installing macOS from ipsw_url (build.sh creates one once, so retries skip the OS install). Empty = install from ipsw_url."
}

variable "account_userName" {
  type        = string
  default     = "admin"
  description = "Name of the macOS local account"
}

variable "account_password" {
  type        = string
  sensitive   = true
  default     = "admin"
  description = "Password for the macOS local account"
}


# Feature toggles for optional steps
variable "enable_auto_login" {
  type        = bool
  default     = true
  description = "Enable auto-login for the user"
}

# Feature toggles for optional steps
variable "enable_passwordless_sudo" {
  type        = bool
  default     = true
  description = "Enable passwordless sudo (required for other steps below that call sudo non-interactively)"
}

variable "enable_spotlight_disable" {
  type        = bool
  default     = true
  description = "Disable Spotlight indexing"
}

variable "enable_safari_automation" {
  type        = bool
  default     = true
  description = "Enable Safari automation setup"
}

variable "enable_screenlock_disable" {
  type        = bool
  default     = true
  description = "Enable screen lock for the user"
}

variable "enable_clipboard_sharing" {
  type        = bool
  default     = true
  description = "Enable clipboard sharing"
}

# -------------------------
# Source Definition
# -------------------------

source "tart-cli" "tart" {
  # Either install macOS from the IPSW (slow), or clone a pristine base VM made once by build.sh
  # (fast; lets you retry the Setup Assistant automation + provisioning without reinstalling macOS).
  from_ipsw    = var.base_vm == "" ? var.ipsw_url : null
  vm_base_name = var.base_vm == "" ? null : var.base_vm
  vm_name      = var.vm_name
  cpu_count    = 4
  memory_gb    = 8
  disk_size_gb = 100
  # Sparse/thin-provisioned disk format; requires macOS 26+ host and Tart v26+
  disk_format  = "asif"
  ssh_username = "${var.account_userName}"
  ssh_password = "${var.account_password}"
  ssh_timeout  = "180s"

  # Automates macOS Setup Assistant
  boot_command = [
    "<wait60s><spacebar>",
    # Language selection.
    # The order of the language list follows the HOST Mac's region (e.g. on an India host it starts
    # "English (India)", "English (UK)", "English", ...), so type-ahead "english" can select the wrong
    # variant and the whole Setup Assistant flow then diverges (different locale/keyboard/panes).
    # Click the exact "English" row instead. <click '...'> is a case-insensitive regex via OCR, so
    # ^English$ matches only the plain "English" row.
    "<wait30s><click '^English$'><wait2s><enter>",
    # Select Country/Region
    # The pane ignores ALL keyboard input until the window is activated by a mouse click (list shows
    # no focus ring, Continue stays greyed), and everything typed before that is silently lost, so
    # every later step runs against the wrong screen. Click once before typing.
    # Do not click the heading ('Select Your Country or Region'): OCR does not reliably read it, and
    # <click>/<wait 'text'> have no timeout, so the build would hang here forever. Instead:
    #  1. wait for the Continue button text (OCR reads it; seen on the pane's first frame), settle 5s;
    #  2. click the first list row. The regex matches any text line except Continue and the menu-bar
    #     input indicator, so it works whichever row the host region preselects (India, United States...).
    "<wait30s><wait '^Continue$'><wait5s><click '^(?!Continue|ABC)[A-Z].{3,}$'><wait2s>united states<wait2s><leftShiftOn><tab><leftShiftOff><spacebar>",
    # Transfer Your Data → Skip
    "<wait10s><tab><tab><tab><spacebar><tab><tab><wait4s><spacebar>",
    # Written and Spoken Languages → Continue
    "<wait10s><leftShiftOn><tab><leftShiftOff><wait4s><spacebar>",
    # Accessibility → Continue
    "<wait10s><leftShiftOn><tab><leftShiftOff><wait4s><spacebar>",
    # Data & Privacy → Continue
    "<wait10s><leftShiftOn><tab><leftShiftOff><wait4s><spacebar>",
    # Create a Mac Account
    "<wait10s><tab><tab><tab><tab><tab><tab>${var.account_userName}<tab>${var.account_userName}<tab>${var.account_password}<tab>${var.account_password}<tab><tab><spacebar><tab><tab><spacebar>",
    # Enable Voice Over (then disable later)
    "<wait120s><leftAltOn><f5><leftAltOff>",
    # Skip Apple ID sign-in
    "<wait10s><leftShiftOn><tab><leftShiftOff><spacebar><up><spacebar>",
    # Are you sure you want to skip signing in with an Apple ID?
    "<wait10s><tab><spacebar>",
    # Terms and Conditions → Agree
    "<wait10s><leftShiftOn><tab><leftShiftOff><spacebar>",
    # I have read and agree to the macOS Software License Agreement
    "<wait10s><tab><spacebar>",
    # Age Range → Adult
    "<wait10s><tab><tab><tab><spacebar>",
    # Location Services → Skip
    "<wait10s><leftShiftOn><tab><leftShiftOff><spacebar>",
    # Are you sure you don't want to use Location Services?
    "<wait10s><tab><spacebar>",
    # Time Zone → Set UTC
    "<wait10s><tab><tab><tab>UTC<enter><leftShiftOn><tab><leftShiftOff><spacebar>",
    # Analytics → Skip
    "<wait10s><leftShiftOn><tab><leftShiftOff><spacebar>",
    # Screen Time → Skip
    "<wait10s><tab><tab><spacebar>",
    # Siri → Skip
    "<wait10s><tab><spacebar><leftShiftOn><tab><leftShiftOff><spacebar>",
    # You Mac is Ready for FileVault
    "<wait10s><leftShiftOn><tab><tab><leftShiftOff><spacebar>",
    # Mac Data Will Not Be Securely Encrypted
    "<wait10s><tab><spacebar>",
    # Choose Look → Default
    "<wait10s><leftShiftOn><tab><leftShiftOff><spacebar>",
    # Auto Update → Enable
    "<wait10s><tab><tab><spacebar>",
    # Welcome Screen → Enter Desktop
    "<wait20s><spacebar>",
    # Disable Voice Over
    "<wait10s><leftAltOn><f5><leftAltOff>",
    # Enable keyboard navigation (for later system tweaks)
    "<wait10s><leftAltOn><spacebar><leftAltOff>Terminal<wait10s><enter>",
    "<wait20s>defaults write NSGlobalDomain AppleKeyboardUIMode -int 3<enter>",
    # Now that the installation is done, open "System Settings"
    # On Tahoe opening System Settings through Spotlight is not very reliable, sometimes opens System information
    # Open System Settings → Sharing
    "<wait10s>open '/System/Applications/System Settings.app'<enter>",
    "<wait120s>",
    # Navigate to "Sharing"
    "<wait10s><leftCtrlOn><f2><leftCtrlOff><right><right><right><down>Sharing<enter>",
    # Navigate to "Screen Sharing" and enable it
    "<wait10s><tab><tab><tab><tab><tab><spacebar>",
    # Type in the password to allow enabling Screen Sharing
    "<wait10s>${var.account_password}<enter>",
    # Enable Remote Login
    "<wait10s><tab><tab><tab><tab><tab><tab><tab><tab><tab><tab><tab><tab><spacebar>",
    # Quit System Settings
    "<wait10s><leftAltOn>q<leftAltOff>",
    # Disable Gatekeeper via Terminal
    "<wait10s><leftAltOn><spacebar><leftAltOff>Terminal<enter>",
    "<wait10s>sudo spctl --global-disable<enter>",
    "<wait10s>${var.account_password}<enter>",
    # Disable Gatekeeper via System Settings
    "<wait10s>open '/System/Applications/System Settings.app'<enter>",
    "<wait10s><leftCtrlOn><f2><leftCtrlOff><right><right><right><down>Privacy & Security<enter>",
    "<wait10s><leftShiftOn><tab><tab><tab><tab><tab><tab><leftShiftOff>",
    "<wait10s><down><wait1s><down><wait1s><enter>",
    "<wait10s>${var.account_password}<enter>",
    "<wait10s><leftShiftOn><tab><leftShiftOff><wait1s><spacebar>",
    # Quit System Settings
    "<wait10s><leftAltOn>q<leftAltOff>",
    # Quit Terminal
    "<wait10s><leftAltOn>q<leftAltOff>",
  ]
  
  # Run the VM headless (tart --no-graphics): no VM window opens on the desktop, so it cannot be
  # clicked into, typed into or closed by accident while Packer drives Setup Assistant over VNC
  # (Packer's VNC typing and OCR do not need the window). You can use other apps normally.
  headless = true

  run_extra_args = [
      "--no-audio"
    ]

  create_grace_time  = "30s"
  recovery_partition = "keep"
}

# -------------------------
# Build Section
# -------------------------
build {
  sources = ["source.tart-cli.tart"]

  provisioner "shell" {
    inline = [
      "set -euxo pipefail",

      # Passwordless sudo
      "if [ \"${var.enable_passwordless_sudo}\" = \"true\" ]; then",
      "  echo \"Enabling passwordless sudo for ${var.account_userName}...\"",
      "  echo \"${var.account_password}\" | sudo -S sh -c \"mkdir -p /etc/sudoers.d/; echo '${var.account_userName} ALL=(ALL) NOPASSWD: ALL' | EDITOR=tee visudo /etc/sudoers.d/${var.account_userName}-nopasswd\"",
      "fi",

      # Auto-login
      "if [ \"${var.enable_auto_login}\" = \"true\" ]; then",
      "   curl -f https://raw.githubusercontent.com/karthikeyan-mac/Virtualization_macOS/refs/heads/main/kcpasswordgen.sh -o /tmp/kcpasswordgen.sh",
      "   encoded_value=\"$(bash /tmp/kcpasswordgen.sh \"${var.account_password}\")\"",
      "   echo \"Enabling passwordless login\"",
      "   echo \"$encoded_value\" | sudo xxd -r - /etc/kcpassword",
      "   echo \"$encoded_value\"",
      "   sudo defaults write /Library/Preferences/com.apple.loginwindow autoLoginUser ${var.account_userName}",
      "fi",

      # Screensaver disable (always on)
      "echo \"Disabling screensaver...\"",
      "sudo defaults write /Library/Preferences/com.apple.screensaver loginWindowIdleTime 0",
      "defaults -currentHost write com.apple.screensaver idleTime 0",

      # Prevent sleep (always on)
      "echo \"Preventing system sleep...\"",
      "sudo systemsetup -setsleep Off 2>/dev/null",

      # Safari automation
      "if [ \"${var.enable_safari_automation}\" = \"true\" ]; then",
      "   echo \"Enabling Safari automation...\"",
      "   /Applications/Safari.app/Contents/MacOS/Safari &",
      "   SAFARI_PID=$!",
      "   disown",
      "   sleep 30",
      "   kill -9 \"$SAFARI_PID\" || true",
      "   sudo safaridriver --enable",
      "fi",

      # Screen lock disable
      "if [ \"${var.enable_screenlock_disable}\" = \"true\" ]; then",
      "   echo \"Disabling screen lock...\"",
      "   sysadminctl -screenLock off -password \"${var.account_password}\"",
      "fi",

      # Spotlight disable
      "if [ \"${var.enable_spotlight_disable}\" = \"true\" ]; then",
      "   echo \"Disabling Spotlight indexing...\"",
      "   sudo mdutil -a -i off",
      "fi",

      # Install Tart guest agent
      "if [ \"${var.enable_clipboard_sharing}\" = \"true\" ]; then",
      "   echo \"Installing tart guest agent to enable Clipboard sharing...\"",
      "   /bin/bash -c \"$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)\"",
      "   /opt/homebrew/bin/brew tap openai/tools",
      "   /opt/homebrew/bin/brew trust openai/tools || true",
      "   /opt/homebrew/bin/brew install openai/tools/tart-guest-agent",
      "   curl -f https://raw.githubusercontent.com/cirruslabs/macos-image-templates/refs/heads/main/data/tart-guest-agent.plist -o tart-guest-agent.plist",
      "   sudo mv tart-guest-agent.plist /Library/LaunchAgents/org.cirruslabs.tart-guest-agent.plist",
      "   sudo chown -R root:wheel /Library/LaunchAgents/org.cirruslabs.tart-guest-agent.plist",
      "fi",
      
      # Set ComputerName
      " computerName=\"VM-TART-$(jot -r 1 1000 9999)\"",
      " sudo scutil --set HostName $computerName",
      " sudo scutil --set LocalHostName $computerName",
      " sudo scutil --set ComputerName $computerName",
    ]
  }
}
