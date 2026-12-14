{ pkgs, ... }:
{
  home.file = {
    ".zshrc" = {
      source = ../../zsh/zshrc;
      enable = true;
    };
    ".zprofile" = {
      source = ../../zsh/zprofile;
      enable = true;
    };
    ".config/git" = {
      source = ../../git;
      enable = true;
    };
    ".config/atuin" = {
      source = ../../atuin;
      enable = true;
    };
    ".lesskey" = {
      source = ../../less;
      enable = true;
    };
    ".config/starship.toml" = {
      source = ../../starship/starship.toml;
      enable = true;
    };
    ".config/scripts" = {
      source = ../../scripts;
      enable = true;
    };
    ".zsh/plugins/zsh-autosuggestions" = {
      source = "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions";
      enable = true;
    };
    ".zsh/plugins/zsh-syntax-highlighting" = {
      source = "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting";
      enable = true;
    };
    ".zsh/plugins/fzf-tab" = {
      source = "${pkgs.zsh-fzf-tab}/share/fzf-tab";
      enable = true;
    };
    ".cache/starship/.keep" = {
      text = "";
      enable = true;
    };
    ".cache/carapace/.keep" = {
      text = "";
      enable = true;
    };
  };
}
