#!/bin/bash
# Builds the workshop VM in two stages, while keeping this Mac awake.
#
#   Stage 1 (once)   Install macOS from the IPSW into a pristine, never-booted base VM
#                    (default name: tahoe-base-266). Slow; done only if the base is missing.
#   Stage 2 (retry)  Packer clones the base, types through Setup Assistant and provisions it
#                    into the final VM (tahoe-workshop-266). If it fails, just run this again:
#                    the base is untouched, so macOS is NOT reinstalled.
#
# The build runs under `caffeinate` so an idle Mac does not sleep and pause the VM:
#   -i prevent idle sleep   -m prevent disk idle sleep   -s prevent system sleep (on AC power)
# The display may still sleep and you can use other apps normally. Keep the Mac plugged in and the
# lid open: closing the lid sleeps a MacBook regardless of caffeinate.
#
# Usage:
#   ./build.sh                 # create the base if missing, then build the VM from it
#   ./build.sh base            # only create the base VM (stage 1)
#   ./build.sh reinstall       # delete the base VM and recreate it from the IPSW, then build
#   ./build.sh -- <args>       # extra args are passed to `packer build` (e.g. -- -on-error=abort)
# Environment: BASE_VM=<name> overrides the base VM name.
set -eEuo pipefail
cd "$(dirname "$0")"

TEMPLATE="manageengine_macos26.6.2_tahoe-tart.pkr.hcl"
BASE_VM="${BASE_VM:-tahoe-base-266}"
# Keep in sync with disk_size_gb / disk_format in the template's source block.
DISK_SIZE_GB=100
DISK_FORMAT=asif

command -v packer >/dev/null || { echo "packer not found (brew install hashicorp/tap/packer)"; exit 1; }
command -v tart >/dev/null || { echo "tart not found (brew install cirruslabs/cli/tart)"; exit 1; }

mode="build"
case "${1:-}" in
  base|reinstall) mode="$1"; shift ;;
esac
[ "${1:-}" = "--" ] && shift

./check-host.sh 26
packer init "$TEMPLATE"

# Single source of truth for the IPSW URL and the final VM name: the template's variable defaults.
tpl_var() { packer inspect "$TEMPLATE" | sed -n "s/^var\.$1: \"\(.*\)\"\$/\1/p"; }
IPSW_URL="$(tpl_var ipsw_url)"
VM_NAME="$(tpl_var vm_name)"
[ -n "$IPSW_URL" ] && [ -n "$VM_NAME" ] || { echo "Could not read ipsw_url/vm_name from $TEMPLATE"; exit 1; }

vm_exists() { tart list --format json 2>/dev/null | grep -q "\"Name\" : \"$1\""; }

create_base() {
  local partial="$BASE_VM.partial"
  vm_exists "$partial" && tart delete "$partial"
  echo "Stage 1: installing macOS into base VM '$BASE_VM' (one time, slow)..."
  # Build under a temporary name so an interrupted install never leaves a half-made base behind.
  trap 'tart delete "$partial" >/dev/null 2>&1 || true' ERR INT TERM
  caffeinate -ims tart create --from-ipsw "$IPSW_URL" --disk-size "$DISK_SIZE_GB" --disk-format "$DISK_FORMAT" "$partial"
  tart rename "$partial" "$BASE_VM"
  trap - ERR INT TERM
  echo "Base VM '$BASE_VM' is ready."
}

[ "$mode" = "reinstall" ] && vm_exists "$BASE_VM" && tart delete "$BASE_VM"
vm_exists "$BASE_VM" || create_base
[ "$mode" = "base" ] && exit 0

if vm_exists "$VM_NAME"; then
  echo "A VM named '$VM_NAME' already exists (from a previous or failed build)."
  echo "Delete it first if you want to rebuild:  tart delete $VM_NAME"
  exit 1
fi

echo "Stage 2: cloning '$BASE_VM' and running Setup Assistant automation + provisioning..."
exec caffeinate -ims packer build -var "base_vm=$BASE_VM" "$@" "$TEMPLATE"
