{
  buildNpmPackage,
  fetchFromGitHub,
  lib,
}:
buildNpmPackage (finalAttrs: {
  pname = "pi-claude-bridge";
  version = "0.13.2";

  src = fetchFromGitHub {
    owner = "elidickinson";
    repo = "pi-claude-bridge";
    tag = "v${finalAttrs.version}";
    hash = "sha256-yL/A7+wm/l4smzi6HOXv3ocMLV6tqkw6Vyh/EOx/Iog=";
  };

  npmDepsHash = "sha256-CPwQO76XLihf2sSb5g1BeGKeVvBog7SrXEuNkFQNzQ0=";
  # Skip `devDependencies` and the SDK's unpatched native claude binaries.
  npmInstallFlags = [
    "--omit=dev"
    "--omit=optional"
  ];
  dontNpmBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -r package.json src node_modules "$out/"

    runHook postInstall
  '';

  meta = {
    description = "Pi extension that uses Claude Code as a model provider";
    homepage = "https://github.com/elidickinson/pi-claude-bridge";
    license = lib.licenses.mit;
    platforms = lib.platforms.unix;
  };
})
