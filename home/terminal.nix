{ pkgs, render, ... }:
{
  programs = {
    nix-index.enable = true;
    nix-index-database.comma.enable = true;
    direnv = {
      enable = true;
      nix-direnv.enable = true;
      # The hand-written .zshrc loads the hook.
      enableZshIntegration = false;
    };
  };

  home = {
    # Foot's server can outlive a system switch and pass stale colors to new shells.
    file.".zshrc".text = ''
      export NEWT_COLORS="${import ../config/newt.nix}"
    '' + render ../config/zsh/.zshrc;
  };
  xdg.configFile = {
    "zsh/autosuggestions.zsh".source =
      "${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh";
    "zsh/highlighting.zsh".source =
      "${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh";
    "nvim/init.lua".text = render ../config/nvim/init.lua;
  };
}
