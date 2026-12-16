{
  config,
  inputs,
  lib,
  osConfig,
  pkgs,
  ...
}: let
  deviceIdentifierHash = builtins.hashString "sha256" "pi:${config.hmUsername}@${osConfig.networking.hostName}";
  deviceIdentifier = "${builtins.substring 0 8 deviceIdentifierHash}-${builtins.substring 8 4 deviceIdentifierHash}-5${builtins.substring 13 3 deviceIdentifierHash}-8${builtins.substring 17 3 deviceIdentifierHash}-${builtins.substring 20 12 deviceIdentifierHash}";
  env = import ../env.nix;
  extensionPackages = import ./extensions {inherit pkgs;};
  models = [
    "claude-bridge/claude-opus-5-5"
    "claude-bridge/claude-fable-5-2"
    "openai/gpt-6.3-astra"
    "openrouter/google/gemini-4-neon"
  ];
  apparmorProfileName = "apparmor-pi-${deviceIdentifier}";
  apparmorProfile = pkgs.runCommand "pi-apparmor-profile" {} ''
    substitute ${./profile.apparmor} "$out" \
      --replace-fail '@apparmorProfiles@' '${pkgs.apparmor-profiles}' \
      --replace-fail '@profileName@' '${apparmorProfileName}'
  '';

  pi = inputs.self.wrappers.pi.wrap {
    inherit pkgs;
    # Set environment variables as weak default, such that nested processes
    # don't re-resolve 1Password references unnecessarily.
    envDefault =
      env
      // {
        ACP_AUTO_UPDATE = "0";
        PI_OFFLINE = "1";
      };
    extensions = ["${extensionPackages.piPermissionSystem}/src/index.ts"];
    # Root extensions are only loaded by the root Pi instance, not by subagents.
    rootExtensions = ["${extensionPackages.billionContextPi}/dist/index.js"];
    runShell = [
      ''
        namespaceFeatures=/sys/kernel/security/apparmor/features/namespaces/mask
        if [[ ! -r "$namespaceFeatures" ]] || [[ "$(<"$namespaceFeatures")" != *userns_create* ]]; then
          echo "The Pi filesystem policy requires AppArmor user-namespace mediation support." >&2
          exit 1
        fi
        if [[ ! -e /sys/kernel/security/apparmor/features/network_v9/af_unix ]]; then
          echo "The Pi filesystem policy requires AppArmor Unix socket mediation support." >&2
          exit 1
        fi
      ''
    ];
    runtimePkgs =
      map (package: {
        data = package;
        prefix = true;
      }) (with pkgs; [
        apparmor-bin-utils
        bash
        coreutils
        direnv
        fd
        git
        nodejs_24
        ripgrep
      ]);
  };
in {
  config.os = lib.mkIf config.features.ai.enable {
    security.apparmor = {
      enable = true;
      policies.${apparmorProfileName} = {
        path = apparmorProfile;
        state = "enforce";
      };
    };
  };

  config.hm = lib.mkIf config.features.ai.enable {
    home = {
      packages = [
        pi
        pkgs.claude-code
      ];

      file = let
        jsonFormat = pkgs.formats.json {};
        permissions = import ./permissions.nix;
      in {
        ".pi/acp.json".source = jsonFormat.generate "pi-acp.json" (import ./acp.nix);
        ".pi/agent/AGENTS.md".text =
          builtins.readFile ./AGENTS.md
          + ''

            ## Bash permissions

            ```json
            ${builtins.toJSON permissions.permission.bash}
            ```
          '';
        ".pi/agent/agents".source = ./agents;
        ".pi/agent/claude-bridge.json".source = jsonFormat.generate "pi-claude-bridge.json" {
          provider = {
            longContextExtraUsage = false;
            pathToClaudeCodeExecutable = lib.getExe pkgs.claude-code;
            plan = "max";
          };
        };
        ".pi/agent/extensions/herdr-agent-state.ts".source = "${pkgs.herdr.src}/src/integration/assets/pi/herdr-agent-state.ts";
        ".pi/agent/extensions/pi-permission-system/config.json".source = jsonFormat.generate "pi-permissions.json" permissions;
        # The extension refuses to overwrite a symlinked local config, so it cannot persist changes.
        ".pi/agent/extensions/pi-permission-system/config.local.json".text = "{}";
        ".pi/agent/keybindings.json".source = ./keybindings.json;
        ".pi/agent/mcp.json".source = jsonFormat.generate "pi-mcp.json" (import ./mcp.nix {inherit inputs lib pkgs;});
        ".pi/agent/pi-apparmor-executor/config.json".source = jsonFormat.generate "pi-apparmor-executor.json" {
          profile = apparmorProfileName;
          excludedEnvironmentVariables = builtins.attrNames env;
        };
        ".pi/agent/pi-herdsman/config.json".source = jsonFormat.generate "pi-herdsman.json" {
          allowAgentModelOverrides = true;
          # Exclude models that are billed per token.
          allowedAgentModels = lib.filter (model: !(lib.hasPrefix "openrouter/" model)) models;
          contextRetirement = false;
          spawnPlacement = "subtree";
        };
        ".pi/agent/prompts" = {
          recursive = true;
          source = ./prompts;
        };
        ".pi/agent/settings.json".source = jsonFormat.generate "pi-settings.json" {
          defaultModel = "claude-opus-5-5";
          defaultProjectTrust = "ask";
          defaultProvider = "claude-bridge";
          defaultThinkingLevel = "high";
          defaultTools = [
            "bash"
            "codemode"
            "edit"
            "find"
            "grep"
            "ls"
            "read"
            "write"
          ];
          deviceId = deviceIdentifier;
          enableAnalytics = false;
          enabledModels = models;
          lastChangelogVersion = pkgs.pi-coding-agent.version;
          packages = [
            "${extensionPackages.piApparmorExecutor}"
            "${extensionPackages.piClaudeBridge}"
            "${extensionPackages.piHerdrPermissions}"
            "${extensionPackages.piHerdsman}"
          ];
          skills = ["${pkgs.herdr}/share/herdr/skills/herdr"];
        };
      };
    };
  };
}
