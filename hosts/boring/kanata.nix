# Share one layout across built-in and external keyboards.
{ lib, ... }:
{
  services.kanata = {
    enable = true;
    keyboards.default = {
      devices = [ ]; # Let Kanata detect keyboards, including newly connected ones.
      extraDefCfg = "process-unmapped-keys yes";
      config = ''
        (defsrc caps)
        (deflayermap (base)
          caps (tap-hold-press 180 180 esc (layer-while-held nav)))
        (deflayermap (nav)
          h left  j down  k up    l rght
          u home  i pgup  o pgdn  p end
          spc C-spc
          c caps)
      '';
    };
  };

  # Start manually after login until the layout has been tested.
  systemd.services.kanata-default.wantedBy = lib.mkForce [ ];
}
