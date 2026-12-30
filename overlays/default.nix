{
  inputs,
  ...
}:
{
  # channels
  # each `channel` is in the form:
  #   name = <channel>
  # e.g.:
  #   stable = inputs.nixpkgs-nixos.legacyPackages."x86_64-linux"
  # would allow pkgs.stable.<pkg> to reference <pkg> from nixpkgs-nixos.
  stable-packages =
    final: prev:
    let
      system = prev.stdenv.system;
      channel = if prev.stdenv.hostPlatform.isDarwin then inputs.nixpkgs-darwin else inputs.nixpkgs-nixos;
    in
    {
      stable = channel.legacyPackages.${system};
    };

  # local packages defined in ./pkgs
  packages = final: prev: {
    zsh-functional = final.callPackage ../pkgs/zsh-functional { };

    # own tools, sources from flake inputs
    git-forkmap = final.python3Packages.callPackage ../pkgs/git-forkmap { src = inputs.git-forkmap; };
    dsc-depgraph = final.python3Packages.callPackage ../pkgs/dsc-depgraph {
      src = inputs.dsc-depgraph;
    };

    vimPlugins = prev.vimPlugins.extend (
      vfinal: vprev: {
        vim-transparent = final.callPackage ../pkgs/vim-transparent { };
        xoria256 = final.callPackage ../pkgs/xoria256 { };
      }
    );
  };

  # packages
  # each `pin` is in the form:
  #   <pkg> = <channel>.<pkg>;
  # e.g.:
  #   R = inputs.nixpkgs-nixos.legacyPackages."x86_64-linux".R
  # would map pkgs.R to the R package from nixpkgs-nixos
  pins =
    final: prev:
    # all platforms
    {
    }
    # darwin specific
    // prev.lib.attrsets.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      # Clang 23 rejects a wrong pointer type here, which breaks podman (via krunkit).
      # Remove once nixpkgs has https://github.com/NixOS/nixpkgs/pull/607718
      gfxstream = prev.gfxstream.overrideAttrs (old: {
        postPatch = old.postPatch + ''
          substituteInPlace host/gl/glestranslator/EGL/MacNative.m \
            --replace-fail 'IOSurfaceRef* surface = (IOSurfaceRef*)iosurface;' \
                           'IOSurfaceRef surface = (IOSurfaceRef)iosurface;'
        '';
      });
    };
}
