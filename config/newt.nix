# Newt widget colors for nmtui, using the same Base16 colors as Foot.
let
  c = import ./base16.nix;
  pair = fg: bg: "#${fg},#${bg}";
  normal = pair c.base05 c.base00;
  focus = pair c.base07 c.base02;
  field = pair c.base05 c.base01;
in
builtins.concatStringsSep ":" [
  "root=${normal}" "roottext=${normal}" "window=${normal}"
  "border=${normal}" "title=${pair c.base0C c.base00}"
  "shadow=${pair c.base00 c.base00}" "label=${normal}"
  "button=${field}" "compactbutton=${field}" "actbutton=${focus}"
  "entry=${field}" "disentry=${pair c.base03 c.base01}"
  "checkbox=${normal}" "actcheckbox=${focus}"
  "listbox=${normal}" "actlistbox=${focus}"
  "sellistbox=${field}" "actsellistbox=${focus}"
  "textbox=${normal}" "acttextbox=${focus}"
  "helpline=${pair c.base03 c.base00}"
  "emptyscale=${pair c.base02 c.base02}" "fullscale=${pair c.base0C c.base0C}"
]
