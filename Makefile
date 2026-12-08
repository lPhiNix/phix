#    ___  __   _        __  ___     __       ____ __
#   / _ \/ /  (_)_ __  /  |/  /__ _/ /_____ / _(_) /__
#  / ___/ _ \/ /\ \ / / /|_/ / _ `/  '_/ -_) _/ / / -_)
# /_/  /_//_/_//_\_\ /_/  /_/\_,_/_/\_\\__/_//_/_/\__/
#
# Makefile for phix configuration.
# Shortcuts to switch, boot, test, build, deploy, install, format, update and
# check the Nix flake.

# Default host to target; falls back to the current short hostname.
HOST ?= $(shell hostname -s)
# Absolute path to the flake (this directory).
FLAKE := $(CURDIR)
# SSH destination for 'make deploy' (user@host).
# Defaults to the primary user on HOST; e.g. make deploy HOST=frost DEPLOY=phinix@10.0.0.5
DEPLOY ?= phinix@$(HOST)
# SSH destination of a fresh machine for 'make install' (root@ or nixos@).
# Required; e.g. make install HOST=foo TARGET=root@10.0.0.5
TARGET ?=

# Declare targets with no matching file.
.PHONY: switch boot test build deploy deploy-boot das-format install fmt update check secrets

# Rebuild the system and switch to the new configuration (require sudo).
switch:
	sudo nixos-rebuild switch --flake $(FLAKE)#$(HOST)

# Stage the new configuration for the next boot without activating it; useful
# for kernel/initrd changes. Requires a reboot to take effect (require sudo).
boot:
	sudo nixos-rebuild boot --flake $(FLAKE)#$(HOST)

# Activate the new configuration at runtime without touching the boot entry.
test:
	sudo nixos-rebuild test --flake $(FLAKE)#$(HOST)

# Build the configuration without activating it.
build:
	nixos-rebuild build --flake $(FLAKE)#$(HOST)

# Rebuild and activate on a remote host over SSH. The flake is evaluated and
# built locally, then the closure is copied to DEPLOY (no repo needed there).
deploy:
	nixos-rebuild switch --flake $(FLAKE)#$(HOST) \
		--target-host $(DEPLOY) --ask-sudo-password

# Stage the next boot configuration on a remote host without activating it.
deploy-boot:
	nixos-rebuild boot --flake $(FLAKE)#$(HOST) \
		--target-host $(DEPLOY) --ask-sudo-password

# Format and mount the DAS using hosts/<host>/das.nix.
# Destructive: wipes the disks defined in that manual layout.
das-format:
	@test -f "$(FLAKE)/hosts/$(HOST)/das.nix" || { \
		echo "Missing $(FLAKE)/hosts/$(HOST)/das.nix"; exit 1; }
	@printf 'This will DESTROY the DAS disks defined in hosts/%s/das.nix. Type "YES" to continue: ' "$(HOST)"; \
		read answer; \
		[ "$$answer" = "YES" ] || { echo "Aborted."; exit 1; }
	scp "$(FLAKE)/hosts/$(HOST)/das.nix" "$(DEPLOY):/tmp/das.nix"
	ssh -t "$(DEPLOY)" \
		'sudo nix run github:nix-community/disko -- \
			--root-mountpoint / \
			--mode destroy,format,mount /tmp/das.nix'

# Install NixOS on a fresh machine via nixos-anywhere (wipes its disk).
# Requires SSH access and passwordless sudo (or root) on the target.
# --extra-files seeds the host age key at /var/lib/sops-nix/key.txt so
# sops-nix can decrypt its secrets on first boot.
install:
	@test -n "$(TARGET)" || { echo "Usage: make install HOST=<host> TARGET=root@<ip>"; exit 1; }
	@printf 'This will DESTROY the disks on %s and install NixOS. Type "YES" to continue: ' "$(TARGET)"; \
		read answer; \
		[ "$$answer" = "YES" ] || { echo "Aborted."; exit 1; }
	nix run .#nixos-anywhere -- --flake $(FLAKE)#$(HOST) --target-host $(TARGET) \
		--extra-files $(FLAKE)/bootstrap/$(HOST)

# Edit the encrypted secrets of a host with sops (requires an admin key).
secrets:
	sops $(FLAKE)/hosts/$(HOST)/secrets.yaml

# Format all .nix files in the repo with Alejandra.
fmt:
	nix fmt .

# Update flake inputs, then format the updated lockfile.
update:
	nix flake update
	nix fmt .

# Validate the whole flake.
check:
	nix flake check
