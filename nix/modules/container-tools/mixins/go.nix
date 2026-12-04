{ lib, ... }:
{
  options.package = lib.mkOption {
    apply =
      pkg:
      if pkg == null then
        null
      else
        pkg.overrideAttrs (
          old:
          if old ? CGO_ENABLED then
            { CGO_ENABLED = 0; }
          else
            {
              env = (old.env or { }) // {
                CGO_ENABLED = 0;
              };
            }
        );
  };
}
