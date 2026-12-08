# DAS disk layout for frost.
#
# This file is intentionally NOT imported by the host configuration.
# It is applied manually, only when the two DAS disks are connected:
#
#   nix run github:nix-community/disko -- \
#     --mode destroy,format,mount ./disko/das.nix
#
# Running it is destructive: it wipes both disks and creates the LUKS2
# containers and the ZFS mirror.
{
  disko.devices = {
    disk = {
      das1 = {
        type = "disk";
        device = "/dev/disk/by-id/ata-ST4000VN006-3CW104_WW6AS02K";
        content = {
          type = "gpt";
          partitions.luks = {
            size = "100%";
            content = {
              type = "luks";
              name = "das1";
              askPassword = true;
              settings.allowDiscards = true;
              content = {
                type = "zfs";
                pool = "tank";
              };
            };
          };
        };
      };

      das2 = {
        type = "disk";
        device = "/dev/disk/by-id/ata-ST4000VN006-3CW104_WW6BHDL4";
        content = {
          type = "gpt";
          partitions.luks = {
            size = "100%";
            content = {
              type = "luks";
              name = "das2";
              askPassword = true;
              settings.allowDiscards = true;
              content = {
                type = "zfs";
                pool = "tank";
              };
            };
          };
        };
      };
    };

    zpool.tank = {
      type = "zpool";
      mode = "mirror";

      options.ashift = "12";

      rootFsOptions = {
        canmount = "off";
        compression = "zstd";
        atime = "off";
        "com.sun:auto-snapshot" = "false";
      };

      mountpoint = "/srv";

      datasets.git = {
        type = "zfs_fs";
        mountpoint = "/srv/git";
        options."com.sun:auto-snapshot" = "true";
      };
    };
  };
}
