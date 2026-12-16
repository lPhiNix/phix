#  _   _ _         ___                 _
# | \ | (_)_  __  / _ \__   _____ _ __| | __ _ _   _ ___
# |  \| | \ \/ / | | | \ \ / / _ \ '__| |/ _` | | | / __|
# | |\  | |>  <  | |_| |\ V /  __/ |  | | (_| | |_| \__ \
# |_| \_|_/_/\_\  \___/  \_/ \___|_|  |_|\__,_|\__, |___/
#                                              |___/
# -------------------------------------------------------
# Nix overlays configuration by lPhiNix
#
# Overlays applied to nixpkgs on every system (see modules/core.nix).
#
{inputs, ...}: {
  additions = final: _prev: import ../pkgs final;

  # Overriding existing nixpkgs packages.
  modifications = final: prev: {
    deno = final.unstablePkgs.deno;

    # Workaround: python3Packages.openexr 3.5.4 requires newer build tools
    # than nixpkgs ships, but it is only a test dependency of
    # pillow-jxl-plugin. Remove once the fix reaches 26.11.
    pythonPackagesExtensions =
      prev.pythonPackagesExtensions
      ++ [
        (finalPython: prevPython: {
          pillow-jxl-plugin = prevPython.pillow-jxl-plugin.overridePythonAttrs {
            doCheck = false;
          };
        })
      ];
  };

  # Expose nixpkgs-unstable as pkgs.unstablePkgs (with unfree allowed).
  unstable-packages = final: _prev: {
    unstablePkgs = import inputs.nixpkgs-unstable {
      system = final.stdenv.hostPlatform.system;
      config.allowUnfree = true;
    };
  };
}
