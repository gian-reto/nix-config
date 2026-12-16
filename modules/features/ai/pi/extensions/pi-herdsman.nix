{
  fetchurl,
  gnutar,
  gzip,
  lib,
  stdenvNoCC,
}: let
  # Note: When upgrading the version, make sure to re-check the tools provided
  # by this extension and update ../permissions.nix accordingly. Also re-check
  # the runtime dependencies, which are no longer bundled.
  version = "0.59.2";
  source = fetchurl {
    url = "https://registry.npmjs.org/pi-herdsman/-/pi-herdsman-${version}.tgz";
    hash = "sha512-DOuvX2/VcJhRrqdZkpL45/X81aZBtWWRUuT31nLnJFlFdShptb7Cm7ouNO3CZj6VcHnSkTXG+pRv2txUjG4wDw==";
  };
  dependencies = [
    {
      name = "graceful-fs";
      source = fetchurl {
        url = "https://registry.npmjs.org/graceful-fs/-/graceful-fs-4.2.12.tgz";
        hash = "sha512-iuyGF2E4oafQfPsRrG2wtY2ILupMhvtdrhzrxB+0VcjsPpSPttpfYdjnGFGsTi5MaJFjI1jOKHPQ6UTbTj9TAw==";
      };
    }
    {
      name = "proper-lockfile";
      source = fetchurl {
        url = "https://registry.npmjs.org/proper-lockfile/-/proper-lockfile-4.1.2.tgz";
        hash = "sha512-TjNPblN4BwAWMXU8s9AEz4JmQxnD1NNL7bNOY/AKUzyamc379FWASUhc/K1pL2noVb+XmZKLL68cjzLsiOAMaA==";
      };
    }
    {
      name = "retry";
      source = fetchurl {
        url = "https://registry.npmjs.org/retry/-/retry-0.12.0.tgz";
        hash = "sha512-9LkiTwjUh6rT555DtE9rTX+BKByPfrMzEAtnlEtdEwr3Nkffwiihqe2bWADg+OQRjt9gl6ICdmB/ZFDCGAtSow==";
      };
    }
    {
      name = "signal-exit";
      source = fetchurl {
        url = "https://registry.npmjs.org/signal-exit/-/signal-exit-3.0.7.tgz";
        hash = "sha512-wnD2ZE+l+SPC/uoS0vXeE9L1+0wuaMqKlfz9AMUo38JsyLSBWSFcHR1Rri62LZc12vLr1gb3jl7iwQhgwpAbGQ==";
      };
    }
  ];
in
  stdenvNoCC.mkDerivation {
    pname = "pi-herdsman";
    inherit version;

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;
    strictDeps = true;
    nativeBuildInputs = [
      gnutar
      gzip
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out"
      tar --extract --gzip --file='${source}' --directory="$out" --strip-components=1

      ${lib.concatMapStringsSep "\n" (dependency: ''
          mkdir -p "$out/node_modules/${dependency.name}"
          tar --extract --gzip --file='${dependency.source}' \
            --directory="$out/node_modules/${dependency.name}" \
            --strip-components=1
        '')
        dependencies}

      runHook postInstall
    '';

    meta = {
      description = "Asynchronous Pi agent orchestration in Herdr panes";
      homepage = "https://github.com/boadij/pi-herdsman";
      license = lib.licenses.asl20;
      platforms = lib.platforms.unix;
    };
  }
