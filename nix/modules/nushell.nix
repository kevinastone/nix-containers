{
  flake.overlays.nushell = final: _prev: {
    writeNuApplication =
      {
        name,
        text ? builtins.readFile file,
        file ? null,
        includes ? [ ],
        runtimeInputs ? [ ],
        extraArgs ? [ ],
      }:
      let
        inherit (final) lib;
        fullText =
          lib.optionalString (includes != [ ]) (
            lib.concatMapStringsSep "\n\n" builtins.readFile includes + "\n\n"
          )
          + text;
      in
      final.writers.writeNuBin name (lib.optionalAttrs (runtimeInputs != [ ] || extraArgs != [ ]) {
        makeWrapperArgs =
          (lib.optionals (runtimeInputs != [ ]) [
            "--prefix"
            "PATH"
            ":"
            (lib.makeBinPath runtimeInputs)
          ])
          ++ extraArgs;
      }) fullText;
  };

  perSystem =
    { pkgs, ... }:
    {
      _module.args.writeNuApplication = pkgs.writeNuApplication;
    };
}
