{
  lib,
  fetchurl,
  stdenvNoCC,
}:
let
  arch =
    {
      x86_64-linux = "amd64";
      aarch64-linux = "arm64";
    }
    .${stdenvNoCC.hostPlatform.system}
      or (throw "silo-plugins: unsupported system ${stdenvNoCC.hostPlatform.system}");

  plugins = {
    "silo.audiobook-metadata" = {
      repo = "silo-plugin-metadata-audiobook";
      version = "0.1.12";
      sha256 = {
        amd64 = "260f605754b1e860d30d427b0be49aa49cf8a7e87d57b96218e61d29eedbfa06";
        arm64 = "b0b39c50b1a0bc0d6a06c4a4d9835b1ea0a1425048cc03661a2649cb6d76fc78";
      };
    };
    "silo.auth.ldap" = {
      repo = "silo-plugin-auth-ldap";
      version = "0.2.1";
      sha256 = {
        amd64 = "cff8c115bae551d2f43943fcbc29dfa3187bbfe2c3afed77fb34fec9acb72704";
        arm64 = "a03798513253979ed1072a5c7d8042c3bbc70552e6c5cb684305059d70eda33c";
      };
    };
    "silo.auth.oidc" = {
      repo = "silo-plugin-auth-oidc";
      version = "0.3.1";
      sha256 = {
        amd64 = "25f9eb6357fed66461279ba9393f6d2abf69a92b8b11fc4756706e8193a725f0";
        arm64 = "1c1ffa1aabddb3b5f8dc7ce1e0c46ffeefcdacad8d7e8530b4f0ec658241d50f";
      };
    };
    "silo.autoscan.arr" = {
      repo = "silo-plugin-autoscan-arr";
      version = "0.1.5";
      sha256 = {
        amd64 = "95af6e508f703604b2267930bdbaeece671cb1c04b7a8c6fcc4d22c5742e41fa";
        arm64 = "783021ebb680b2deaad514e9c52b40bb500f959cd54a6bc07d6d72c6037de2bd";
      };
    };
    "silo.ebook-metadata" = {
      repo = "silo-plugin-metadata-ebook";
      version = "0.1.6";
      sha256 = {
        amd64 = "eb2fdb450507500d558ef80f7db60ffcd40e132ed87bf328e1795ff88d271cef";
        arm64 = "5019ea41771895d35d0397df643faf93adefbfdd3cf130f7126200e4fe4a36dc";
      };
    };
    "silo.manga-metadata" = {
      repo = "silo-plugin-metadata-manga";
      version = "0.1.4";
      sha256 = {
        amd64 = "3c079d3fe635ee6b6ac8aa6679862663dc0719ff7736e1f6708606cdfe1c8200";
        arm64 = "f0158ad3de6b399a61cc3e541370a935e7a7ae778f3ab52095bc4678881a2f04";
      };
    };
    "silo.mdblist" = {
      repo = "silo-plugin-metadata-mdblist";
      version = "0.5.3";
      sha256 = {
        amd64 = "c3fe77f24d4c68a0fe8dd041d6378c5fb70a37d31520f90b9b2983cd133f17e4";
        arm64 = "4c659c97e9b533324d856451d6dddd088ac0ee6703e78794ba0f8c82b166490f";
      };
    };
    "silo.sportarr" = {
      repo = "silo-plugin-metadata-sportarr";
      version = "1.0.7";
      sha256 = {
        amd64 = "a050697720708a4eb6669243e83cba28acf3b2652be44dfd905c95556df3acf8";
        arm64 = "2339cd601d05d77066a727439309fbee6fdab039b1a27d341a13dd3fd57bf88d";
      };
    };
    "silo.theintrodb" = {
      repo = "silo-plugin-markers-theintrodb";
      version = "0.3.2";
      sha256 = {
        amd64 = "cbc53504c4657853e38d10647dacdef037ebbcf1a78da897ac43239274b23f23";
        arm64 = "438ae2b9527c98bffe6a4884e7f075c10c356dbf36f55cff947dfc67c301699b";
      };
    };
    "silo.tmdb" = {
      repo = "silo-plugin-metadata-tmdb";
      version = "1.2.34";
      sha256 = {
        amd64 = "b5a3284c8c6f372b1d5a0f033677589066687dd72731734210a1e80219e9c563";
        arm64 = "afd2a98b38938979e1fd753c6aad73ca903a6c36e1149a36e5bb0f98d69296e4";
      };
    };
    "silo.tvdb" = {
      repo = "silo-plugin-metadata-tvdb";
      version = "1.7.1";
      sha256 = {
        amd64 = "53e4218c33b1c567bc7b1d3a4e67ef88bbcac7683a0104c31a14e68527f0c917";
        arm64 = "ecb543bf33b63b21b75a8a06614e094614a6244f03ff5314dfc17862369911fd";
      };
    };
    "silo.watchprovider.floppy" = {
      repo = "silo-plugin-watchprovider-floppy";
      version = "0.3.4";
      sha256 = {
        amd64 = "8af256dd623088112c895e9821b46477e2fce10dcc4f312c042e85b5b013d617";
        arm64 = "faeffae6b357841decf5e8becb2b78b9b7c764f04b9e6b4b85aab38e5a8688d5";
      };
    };
    "silo.watchprovider.mdblist" = {
      repo = "silo-plugin-watchprovider-mdblist";
      version = "0.4.1";
      sha256 = {
        amd64 = "9ece29fd958732c76101a7fd982b6341f077a53118a315be702d0b23af3d01f8";
        arm64 = "b63fce4928e1c66073ffd2019de03ffaad494668884ba305f6cad31977c8ff88";
      };
    };
    "silo.watchprovider.simkl" = {
      repo = "silo-plugin-watchprovider-simkl";
      version = "0.5.3";
      sha256 = {
        amd64 = "1d819203508908d4674187ec552da55b0afb8a37d8f32b976688dff5d5c24fbf";
        arm64 = "8293f2259952419008b0493eecffc4fbb5b26a9120597481efb6009ac981357c";
      };
    };
  };

  fetched = lib.mapAttrs (
    id: spec:
    fetchurl {
      name = "${id}-${spec.version}-linux-${arch}";
      url = "https://github.com/Silo-Server/${spec.repo}/releases/download/v${spec.version}/plugin-linux-${arch}";
      sha256 = spec.sha256.${arch};
    }
  ) plugins;

  installCommands = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (id: spec: ''
      install -Dm755 "${fetched.${id}}" "$out/share/silo/plugins/${id}/${spec.version}/plugin"
      ln -s "${spec.version}" "$out/share/silo/plugins/${id}/current"
    '') plugins
  );
in
stdenvNoCC.mkDerivation {
  pname = "silo-plugins";
  version = "2026-12-30";

  dontUnpack = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    ${installCommands}
    runHook postInstall
  '';

  passthru = {
    inherit plugins;
  };

  meta = {
    description = "First-party Silo plugin binaries (metadata, auth, markers, watch providers, autoscan)";
    homepage = "https://github.com/Silo-Server/silo-plugins";
    license = lib.licenses.agpl3Only;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
