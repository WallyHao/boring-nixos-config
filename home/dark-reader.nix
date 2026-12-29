{
  callPackage,
  runCommand,
  unzip,
}:
let
  colors = import ../config/base16.nix;
  inherit ((callPackage ../_sources/generated.nix { }).dark-reader) version src;
in
runCommand "dark-reader-${version}" { nativeBuildInputs = [ unzip ]; } ''
  unzip -q ${src} -d "$out"
  cd "$out"
  substituteInPlace background/index.js \
    --replace-fail 'background: "#181a1b"' 'background: "#${colors.base00}"' \
    --replace-fail 'text: "#e8e6e3"' 'text: "#${colors.base05}"' \
    --replace-fail 'chrome.tabs.create({url: getHelpURL()});' 'return;'
''
