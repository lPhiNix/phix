#    _  ___        ___
#   / |/ (_)_ __  / _ \___ _  __
#  /    / /\ \ / / // / -_) |/ /
# /_/|_/_//_\_\ /____/\__/|___/
# --------------------------------
# Dev nix home packages by lPhiNix
#
{pkgs, ...}: {
  home.packages = with pkgs; [
    neovim # CLI IDE

    # Neovim tooling (LSPs managed by Nix, not Mason)
    tree-sitter # Parser builder used by nvim-treesitter (CLI)

    vscode-langservers-extracted # jsonls (JSON LSP)
    yaml-language-server # yamlls (YAML LSP)
    taplo # TOML LSP and formatter
    nil # Nix LSP
    nixfmt # Nix formatter for upstream projects (RFC 166)
    alejandra # Nix formatter for this repo (nix fmt)
    statix # Nix linter

    pkgs.unstablePkgs.opencode # CLI local/remote AI coding client

    direnv # Environments vars loader

    cookiecutter # Generic project scaffolding from templates
  ];
}
