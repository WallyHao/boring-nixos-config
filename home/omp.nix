{ agents, lib, pkgs, personal, ... }:
let
  inherit ((import ../config/proxy.nix).omp) url bypass;
  omp = if !personal then agents.omp else pkgs.symlinkJoin {
    name = "omp-${agents.omp.version}";
    paths = [ agents.omp ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram "$out/bin/omp" \
        --set PI_PROXY "${url}" \
        --set HTTPS_PROXY "${url}" --set https_proxy "${url}" \
        --set HTTP_PROXY "${url}" --set http_proxy "${url}" \
        --set NO_PROXY "${bypass}" --set no_proxy "${bypass}"
    '';
  };

  inherit (import ../config/theme.nix) palette ansi;
  theme = with palette; {
    name = "boring";
    colors = {
      accent = base0A;
      border = base06;
      borderAccent = base0A;
      borderMuted = base02;
      success = base0B;
      error = base08;
      warning = base09;
      muted = base04;
      dim = base03;
      text = base05;
      thinkingText = base04;
      selectedBg = base02;
      userMessageBg = base00;
      userMessageText = base07;
      customMessageBg = base01;
      customMessageText = base05;
      customMessageLabel = base0C;
      toolPendingBg = base01;
      toolSuccessBg = base00;
      toolErrorBg = base01;
      toolTitle = base06;
      toolOutput = base04;
      mdHeading = base0A;
      mdLink = base0D;
      mdLinkUrl = base03;
      mdCode = base0C;
      mdCodeBlock = base05;
      mdCodeBlockBorder = base03;
      mdQuote = base04;
      mdQuoteBorder = base0D;
      mdHr = base02;
      mdListBullet = base09;
      toolDiffAdded = base0B;
      toolDiffRemoved = base08;
      toolDiffContext = base04;
      link = base0D;
      syntaxComment = base03;
      syntaxKeyword = base0E;
      syntaxFunction = base0D;
      syntaxVariable = base06;
      syntaxString = base0B;
      syntaxNumber = base09;
      syntaxType = base0C;
      syntaxOperator = base0A;
      syntaxPunctuation = base04;
      thinkingOff = base03;
      thinkingMinimal = base04;
      thinkingLow = base0C;
      thinkingMedium = base0D;
      thinkingHigh = base0E;
      thinkingXhigh = base09;
      bashMode = base0C;
      pythonMode = base0D;
      btwMode = base0A;
      statusLineBg = base00;
      statusLineSep = base03;
      statusLineModel = base06;
      statusLinePath = base0A;
      statusLineGitClean = base0B;
      statusLineGitDirty = base09;
      statusLineContext = base0D;
      statusLineSpend = base0C;
      statusLineStaged = base0B;
      statusLineDirty = base09;
      statusLineUntracked = base0D;
      statusLineOutput = base04;
      statusLineCost = base0C;
      statusLineSubagents = base0E;
    };
    export = { pageBg = base00; cardBg = base01; infoBg = base02; };
    terminal = {
      background = base00;
      foreground = base05;
      chrome = base00;
      widget = base01;
      inherit ansi;
    };
  };
in
{
  home.packages = [ omp ];

  home.activation.omp = lib.mkIf personal (lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    (
      cd "$HOME"
      set_omp_preference() {
        local current
        current=$(${omp}/bin/omp config get "$1")
        if [ "$current" != "$2" ]; then
          run ${omp}/bin/omp config set "$1" "$2"
        fi
      }
      set_omp_preference task.maxConcurrency 6
      set_omp_preference extendedContext true
      set_omp_preference compaction.keepRecentTokens 64000
      set_omp_preference compaction.handoffSaveToDisk true
      set_omp_preference memory.backend local
    )
  '');

  home.file.".omp/agent/themes/boring.json" = {
    text = builtins.toJSON theme;
    # Leave config.yml writable so omp can manage models and other preferences.
    onChange = ''
      (cd "$HOME" && ${omp}/bin/omp config set theme.dark boring)
    '';
  };
}
