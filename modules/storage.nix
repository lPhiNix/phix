#  _   _ _        ____  _
# | \ | (_)_  __ / ___|| |_ ___  _ __ __ _  __ _  ___
# |  \| | \ \/ / \___ \| __/ _ \| '__/ _` |/ _` |/ _ \
# | |\  | |>  <   ___) | || (_) | | | (_| | (_| |  __/
# |_| \_|_/_/\_\ |____/ \__\___/|_|  \__,_|\__, |\___|
#                                          |___/
# ----------------------------------------------------
# Nix storage module by lPhiNix
#
# Provides ZFS-backed storage for hosts with an encrypted DAS.
#
{
  config,
  lib,
  pkgs,
  utils,
  ...
}: let
  cfg = config.modules.storage;

  pool = "tank";
  keyFile = "/var/lib/nas/das.key";
  importUnit = "zfs-import-${pool}.service";

  datasets = lib.mapAttrsToList (name: ds: ds // {inherit name;}) cfg.datasets;
  mountUnits = map (ds: ds.mountUnit) datasets;

  # { name = "das1"; partLabel = "disk-das1-luks"; } ...
  disks = lib.mapAttrsToList (name: partLabel: {inherit name partLabel;}) cfg.dasDisks;
  cryptsetupUnit = name: "systemd-cryptsetup@${name}.service";
  cryptsetupUnits = map (d: cryptsetupUnit d.name) disks;

  # Services tied to datasets, grouped into the mount units they depend on.
  nasServices = lib.unique (lib.concatMap (ds: ds.services) datasets);
  mountsFor = svc: map (ds: ds.mountUnit) (builtins.filter (ds: builtins.elem svc ds.services) datasets);

  tiedServices = lib.genAttrs nasServices (svc: let
    mounts = mountsFor svc;
  in {
    wantedBy = lib.mkForce (["nas.target"] ++ mounts);
    partOf = ["nas.target"];
    requires = mounts;
    after = mounts;
  });

  ensureDataset = ds: ''
    if ! zfs list "${pool}/${ds.name}" >/dev/null 2>&1; then
      zfs create -o mountpoint=legacy "${pool}/${ds.name}"
    fi
    zfs set com.sun:auto-snapshot=true "${pool}/${ds.name}"
  '';

  # The pool is imported with `zpool import -N` (no mounting), so systemd owns
  # every mount. Create missing datasets as legacy from systemd and apply
  # tmpfiles once the datasets are available.
  datasetsUnit = {
    description = "Create missing DAS datasets";
    # wantedBy (not requiredBy): mounts still wait for it via `before`, but
    # changing this unit on deploy won't unmount them and stop their services.
    wantedBy = mountUnits;
    before = mountUnits;
    after = [importUnit];
    requires = [importUnit];
    # Same as the generated zfs-import service: no implicit default
    # dependencies, otherwise the ordering against sysinit/local-fs.target
    # creates a cycle at shutdown and breaks the stop order (export must
    # precede cryptsetup).
    unitConfig.DefaultDependencies = false;
    path = [pkgs.zfs pkgs.coreutils pkgs.systemd];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${lib.concatStringsSep "\n" (map ensureDataset datasets)}
      systemd-tmpfiles --create
    '';
  };
in {
  options.modules.storage = {
    enable = lib.mkEnableOption "Storage (ZFS)";

    dasDisks = lib.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = {};
      description = "DAS LUKS volumes: mapper name to GPT partition label.";
    };

    datasets = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule ({config, ...}: {
        options = {
          mountpoint = lib.mkOption {
            type = lib.types.str;
            description = "Mount point of the dataset in the pool.";
          };
          services = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [];
            description = "Systemd services that require this dataset's mount.";
          };
          backup = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Include this dataset in restic backups.";
          };
          mountUnit = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
            default = "${utils.escapeSystemdPath config.mountpoint}.mount";
            description = "Systemd mount unit for this dataset.";
          };
        };
      }));
      default = {};
      description = "ZFS datasets that must exist on the encrypted DAS.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.supportedFilesystems = ["zfs"];
    boot.zfs.forceImportRoot = false;
    boot.zfs.extraPools = [pool];

    # HDDs in the DAS: TRIM is not useful.
    services.zfs.trim.enable = false;

    services.zfs.autoScrub.enable = true;

    # Local snapshots for point-in-time recovery.
    services.zfs.autoSnapshot = {
      enable = true;
      flags = "-k -p --utc";
    };

    # LUKS volumes of the DAS. `noauto` keeps them out of cryptsetup.target:
    # the udev rules below start them whenever the disks show up.
    environment.etc.crypttab = {
      enable = true;
      text =
        lib.concatStringsSep "\n" (
          map (d: "${d.name} /dev/disk/by-partlabel/${d.partLabel} ${keyFile} luks,discard,noauto") disks
        )
        + "\n";
    };

    services.udev.extraRules = ''
      # Open the DAS LUKS volumes as soon as their partitions appear (at boot
      # or when the DAS is powered on later).
      ${lib.concatMapStringsSep "\n" (
          d: ''ACTION=="add", SUBSYSTEM=="block", ENV{ID_PART_ENTRY_NAME}=="${d.partLabel}", ENV{SYSTEMD_WANTS}+="${cryptsetupUnit d.name}"''
        )
        disks}

      # Once the LUKS mapping exists, import the pool and start the DAS services.
      # device-mapper emits "change" when cryptsetup creates the mapping.
      ${lib.concatMapStringsSep "\n" (
          d: ''ACTION=="add|change", SUBSYSTEM=="block", ENV{DM_NAME}=="${d.name}", ENV{SYSTEMD_WANTS}+="${importUnit} nas.target"''
        )
        disks}
    '';

    # Directory that holds the DAS keyfile on the encrypted root.
    systemd.tmpfiles.rules = [
      "d ${builtins.dirOf keyFile} 0700 root root -"
    ];

    # Services that need the encrypted DAS join this target.
    systemd.targets.nas = {
      description = "Services that require the encrypted DAS";
      wantedBy = [];
    };

    # One systemd mount unit per dataset. `noauto` keeps them out of
    # local-fs.target: each mount unit is started on demand by the services
    # that require it (which in turn pulls the generated zfs-import service).
    fileSystems = lib.listToAttrs (
      map (ds:
        lib.nameValuePair ds.mountpoint {
          device = "${pool}/${ds.name}";
          fsType = "zfs";
          options = ["noauto"];
        })
      datasets
    );

    # Tie every service declared on a dataset to its mount units: starting the
    # mount starts the service, stopping it stops the service, and nas.target
    # pulls everything in when the DAS is unlocked.
    #
    # The generated import unit is active while the pool is imported and
    # NixOS already orders it before every mount. Reuse its stop phase to
    # export the pool before cryptsetup closes the LUKS mappings.
    systemd.services =
      tiedServices
      // {
        "zfs-import-${pool}" = {
          after = cryptsetupUnits;
          path = [pkgs.zfs pkgs.coreutils];
          restartIfChanged = false;
          preStop = ''
            if zpool list -H -o name ${pool} >/dev/null 2>&1; then
              sync
              zpool export ${pool}
            fi
          '';
        };

        "nas-datasets" = datasetsUnit;
      };
  };
}
