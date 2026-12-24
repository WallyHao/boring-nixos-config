{
  fetchurl,
  runCommand,
  unzip,
}:
let
  colors = import ../config/base16.nix;
  version = "4.9.137";
  src = fetchurl {
    url = "https://github.com/darkreader/darkreader/releases/download/v${version}/darkreader-chrome-mv3.zip";
    hash = "sha256-ApBw9JNduULhzLou3grlQEmRi5qNcHQdGSGV8Mj6xls=";
  };
in
runCommand "dark-reader-${version}" { nativeBuildInputs = [ unzip ]; } ''
  unzip -q ${src} -d "$out"
  cd "$out"
  substituteInPlace background/index.js \
    --replace-fail 'background: "#181a1b"' 'background: "#${colors.base00}"' \
    --replace-fail 'text: "#e8e6e3"' 'text: "#${colors.base05}"' \
    --replace-fail 'chrome.tabs.create({url: getHelpURL()});' 'return;'
''
