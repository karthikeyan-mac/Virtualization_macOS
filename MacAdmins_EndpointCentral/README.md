# Mac Admins India × ManageEngine Endpoint Central Workshop — VM Setup

Bengaluru · Saturday, 12 December 2026 · Aloft Bengaluru Outer Ring Road

Build a clean macOS virtual machine on your own Mac **before the workshop** so you can enroll it in ManageEngine Endpoint Central during the hands-on session. These templates create a plain VM with a local admin account. They include **no MDM profile or enrollment**; you'll do that in the workshop.

> **Apple Silicon only.** This workshop setup works only on Apple Silicon Macs (M1 or later). Intel Macs are not supported.

## Pick your VM

| Template | VM you get | Host Mac must be on | Default VM name |
|---|---|---|---|
| `manageengine_macos26.6.2_tahoe-tart.pkr.hcl` | macOS Tahoe **26.6.2** | **macOS 26.6.2 or later** | `tahoe-workshop-266` |

> **Note: macOS 27 (Golden Gate) is not included.** macOS 27 currently has MDM enrollment issues, which are reported to be fixed in macOS 27.3 beta. Until then, please use the Tahoe 26.6.2 VM for the workshop.

## ⚠️ Your Mac's OS must be the same or newer than the VM

A Mac cannot create a VM that runs a newer macOS than its own. Check your version first (Apple menu → About This Mac, or run `sw_vers -productVersion`).

| Your Mac runs | Can build Tahoe 26.6.2 VM? |
|---|---|
| macOS 26.2 | ❌ No. Update to 26.6.2 or later |
| macOS 26.6.2 or later | ✅ Yes |

If you're below the required version, update first: **System Settings → General → Software Update**. Do this at home rather than at the venue, as updates are large.

The script `check-host.sh` does this check for you (see step 3).

## Requirements

- **Apple Silicon Mac** (M1 or later). Intel Macs are not supported.
- Host macOS version as in the tables above.
- **At least 16 GB RAM** (the VM uses 8 GB) and **60 GB or more free disk space**. The IPSW download is about 17 GB, and the VM disk is thin-provisioned (it grows as used, up to 100 GB).
- [Homebrew](https://brew.sh)
- Good internet. Run the build **at home**, not on venue Wi-Fi.

## Steps

### 1. Install the tools

```bash
brew install cirruslabs/cli/tart hashicorp/tap/packer
tart --version
```

### 2. Get these files

```bash
git clone https://github.com/karthikeyan-mac/Virtualization_macOS.git
cd Virtualization_macOS/MacAdmins_EndpointCentral
```

### 3. Check your Mac can build the VM

```bash
./check-host.sh 26    # for the Tahoe 26.6.2 VM
```

It must print `OK`. If it prints `FAIL`, update macOS (see above) before continuing.

### 4. Build the VM

```bash
./build.sh
```

`build.sh` runs the host check and `packer init`, then builds in two stages under `caffeinate`, which keeps your Mac awake for the whole build:

1. **Base VM (once):** downloads the IPSW and installs macOS into a pristine base VM named `tahoe-base-266`. This is the slow part and is skipped on later runs.
2. **Workshop VM (repeatable):** Packer clones the base, types through Setup Assistant, creates the account and applies the settings, producing `tahoe-workshop-266`.

The whole thing takes **30–60 minutes** the first time. **If stage 2 fails, delete the half-built VM (`tart delete tahoe-workshop-266`) and run `./build.sh` again.** The base VM is untouched, so macOS is not downloaded or installed again.

| Command | What it does |
|---|---|
| `./build.sh` | Creates the base VM if it is missing, then builds the workshop VM from it |
| `./build.sh base` | Only creates the base VM |
| `./build.sh reinstall` | Deletes the base VM, reinstalls macOS from the IPSW, then builds |

The base VM uses extra disk space (about 25 GB) until you delete it with `tart delete tahoe-base-266`. You can do that once your workshop VM works.

(Without the script, the single-stage equivalent is `packer init manageengine_macos26.6.2_tahoe-tart.pkr.hcl && caffeinate -ims packer build manageengine_macos26.6.2_tahoe-tart.pkr.hcl`, which reinstalls macOS every time.)

On Tahoe the build types into Setup Assistant for you. The VM runs headless (no VM window opens), so you **can keep using your Mac and other apps normally** while it runs. Just keep these in mind:

- Keep the Mac **plugged in and the lid open**. If the Mac sleeps, the VM pauses and the automation breaks. A closed MacBook lid sleeps the Mac even under `caffeinate`.
- Don't stop the build (Ctrl-C) or quit Terminal while it runs.
- Don't start the VM yourself with `tart run` while the build is in progress.

### 5. Start the VM

```bash
tart list                          # confirm your VM is there
tart run tahoe-workshop-266
```

Log in (auto-login is on) with:

- **Username:** `admin`
- **Password:** `admin`

### 6. Bring it to the workshop

Bring your Mac **charged**, with the VM built and tested. Enrollment in ManageEngine Endpoint Central will be covered during the hands-on session.

## Clone & Run VM

Keep the VM you built as a clean original and work on a clone. Replace `tahoe-workshop-266` with your VM's name (`tart list` shows it).

```bash
# Clone your VM
tart clone tahoe-workshop-266 prod-test-vm

# Give the clone a random serial number and MAC address, and fit the display to the window
tart set prod-test-vm --display-refit --random-serial --random-mac

# Run it, sharing your home folder (appears in the VM at /Volumes/My Shared Files/SharedFolder)
tart run prod-test-vm --dir=SharedFolder:~
```

For more options, see the [main README](../README.md).

## Troubleshooting

| Problem | Fix |
|---|---|
| `check-host.sh` prints FAIL | Your Mac's macOS is older than the VM. Update it. |
| Build fails or hangs partway | Delete the half-built VM (`tart delete tahoe-workshop-266`) and run `./build.sh` again. The base VM is reused, so macOS is not reinstalled. |
| Build sits at `Typing commands with key interval 100ms...` or Setup Assistant ends up on the wrong screen | Fixed in the current template. The Setup Assistant language list is ordered by your Mac's region (e.g. "English (India)" and "English (UK)" come first on some Macs), which used to select the wrong language and derail the typed steps. Pull the latest version of this folder, delete the half-built VM and rebuild. |
| Out of disk space | Free up 60 GB or more, then retry. Delete failed VMs with `tart delete`. |

Need help? Ask in the Mac Admins India community channel before the event.
