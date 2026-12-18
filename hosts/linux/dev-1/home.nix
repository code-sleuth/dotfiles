{ config, lib, pkgs, ... }:
let
  email = "code.ibra@gmail.com";
  signingKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDZp/SASXTPIN1vwqNykbSaB796ysbhezGvFJFAwt1W5";
in
{
  imports = [
    ../../../home/shell.nix
    ../../../home/programs/bat/bat.nix
    ../../../home/programs/helix/helix.nix
  ];

  home.username = "code";
  home.homeDirectory = "/work/code";
  home.stateVersion = "27.05";

  home.packages = with pkgs; [
    ansible
    ansible-lint
    atuin
    bun
    carapace
    cilium-cli
    clang-tools
    cmake
    delve
    diff-so-fancy
    eza
    fd
    fzf
    gdb
    gh
    go
    just
    just-lsp
    kind
    kubectl
    kubernetes-helm
    nil
    ninja
    nixd
    perl
    ripgrep
    rustup
    starship
    terraform
    yaml-language-server
    yq-go
    zoxide
  ];

  home.file.".config/git-identity".text = ''
    [user]
        email = ${email}
        signingkey = ${config.home.homeDirectory}/.ssh/github-signing
    [gpg]
        format = ssh
    [gpg "ssh"]
        allowedSignersFile = ${config.home.homeDirectory}/.config/git-allowed-signers
    [credential "https://github.com"]
        helper =
        helper = !${pkgs.gh}/bin/gh auth git-credential
  '';

  home.file.".config/git-allowed-signers".text = ''
    ${email} namespaces="git" ${signingKey}
  '';

  home.file.".config/zed/settings.json".text = builtins.toJSON {
    lsp.gopls.binary = {
      path = "${config.home.profileDirectory}/bin/gopls";
      env.PATH = "${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
    };
    lsp.clangd.binary.path = "${config.home.profileDirectory}/bin/clangd";
    lsp.rust-analyzer.binary = {
      path = "${config.home.profileDirectory}/bin/rust-analyzer";
      env.PATH = "${config.home.homeDirectory}/.cargo/bin:${config.home.profileDirectory}/bin:/run/current-system/sw/bin";
    };
    languages = lib.genAttrs [ "C" "C++" "Objective-C" "Objective-C++" "Swift" ] (_: {
      language_servers = [ "!sourcekit-lsp" "..." ];
    });
  };

  services.rex = {
    enable = true;
    tailscale = {
      enable = true;
      hostname = "rex-dev-1";
      allowTailnetMembers = true;
      advertiseTags = [ "tag:rex" ];
      authKeyFile = "${config.home.homeDirectory}/.config/rex/tailscale-auth-key";
    };
  };
  programs.rex.config = ../../../rex/init.lua;

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;
  };

  programs.home-manager.enable = true;
}
