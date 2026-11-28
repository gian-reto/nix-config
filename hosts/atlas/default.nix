{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  osModules = [
    inputs.disko.nixosModules.disko
    ./disk-configuration.nix
    ./hardware-configuration.nix
  ];

  # Enable my modules!
  gui.enable = true;

  # Enable & configure individual features.
  features = {
    android.enable = true;
    desktop.monitors = {
      main = {
        id = "DP-3"; # Physical position: 1st (leftmost).
        width = 3840;
        height = 2160;
        scale = 1.0;
        refreshRate = 120;
        rotation = 0;
        position = "0x0"; # Leftmost position.
      };
      secondary = {
        id = "HDMI-A-1"; # Physical position: 2nd.
        width = 3840;
        height = 2160;
        scale = 1.0;
        refreshRate = 120;
        rotation = 0;
        position = "3840x0"; # To the right of main.
      };
      tertiary = {
        id = "DP-2"; # Physical position: 3rd.
        width = 3840;
        height = 2160;
        scale = 1.0;
        refreshRate = 120;
        rotation = 0;
        position = "7680x0"; # To the right of secondary.
      };
      quaternary = {
        id = "DP-1"; # Physical position: 4th (rightmost).
        width = 3840;
        height = 2160;
        scale = 1.0;
        refreshRate = 120;
        rotation = 0;
        position = "11520x0"; # Rightmost position.
      };
    };
    distributed-builds = {
      enable = true;

      # Only use nixbuild.net on-demand.
      enableNixIntegration = false;
    };
    ollama.enable = true;
    steam.enable = true;
    virtualization.enable = true;
    wireguard = {
      enable = true;
      clientAddress = "10.0.100.3/32";
    };
  };

  # Machine-specific configuration.
  os = {
    nixpkgs.config = {
      allowUnfree = true;
      allowUnfreePredicate = _: true;
    };

    boot = {
      loader = {
        systemd-boot = {
          enable = true;
          consoleMode = "max";
        };
        efi.canTouchEfiVariables = true;
      };
    };

    # Not needed, as `discard=async` is enabled by default for btrfs (https://wiki.archlinux.org/title/Btrfs#SSD_TRIM).
    services.fstrim.enable = false;

    networking = {
      hostName = "atlas";
    };

    # TODO: Remove after printer testing is done.
    hardware.printers = lib.mkIf config.features.printing.enable {
      ensureDefaultPrinter = "Citizen_PMU3300";

      ensurePrinters = [
        {
          description = "Citizen PMU3300 Thermal Printer";
          deviceUri = "usb://CITIZEN/PMU3300?serial=00000000";
          model = "raw";
          name = "Citizen_PMU3300";
        }
      ];
    };

    # Only needed for `trantor` VM.
    #
    # systemd.sockets."https-loop-proxy" = {
    #   wantedBy = ["sockets.target"];
    #   listenStreams = ["127.0.0.1:443" "[::1]:443"];
    # };
    # systemd.services."https-loop-proxy".serviceConfig.ExecStart = "${pkgs.systemd}/lib/systemd/systemd-socket-proxyd 127.0.0.1:8443";

    # System wide packages.
    environment = {
      systemPackages = with pkgs; [
        # Some additional tools.
        mesa-demos
        pciutils
        vulkan-tools
        rocmPackages.rocminfo
      ];
    };

    # Enable GPU stuff.
    boot.initrd.kernelModules = ["amdgpu"];
    boot.kernelParams = [
      # Disable pcie active state power management.
      "amdgpu.aspm=0"
      # Disable bidirectional application CPU/GPU TDP power management.
      "amdgpu.bapm=0"
      # Disable runtime power management.
      "amdgpu.runpm=0"
      # Disable active state power management.
      "pcie_aspm=off"
      # DC_DISABLE_PSR: Panel Self-Refresh, causes display hangs.
      # See:
      # - https://gitlab.freedesktop.org/drm/amd/-/issues/4141
      # - https://www.kernel.org/doc/html/latest/gpu/amdgpu/driver-core.html#c.DC_DEBUG_MASK
      "amdgpu.dcdebugmask=0x10"
      # Disable PP_GFXOFF_MASK: Dynamic graphics engine power control.
      "amdgpu.ppfeaturemask=0xf7fff"
    ];
    hardware = {
      graphics = {
        enable = true;
        enable32Bit = true;
      };

      amdgpu = {
        opencl.enable = true;
      };
    };
    environment.variables = {
      HSA_OVERRIDE_GFX_VERSION = "10.3.0"; # `gfx1030` for RX 6900 XT.
      AMD_VULKAN_ICD = "RADV"; # Force RADV over AMDVLK.
    };
    services.lact.enable = true;
    environment.etc."lact/config.yaml".source = ./lact.yaml;
    systemd.services.lactd.restartTriggers = [./lact.yaml];

    systemd.tmpfiles.rules = [
      "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
    ];

    services.openssh.enable = true;
    users.users.root = {
      openssh.authorizedKeys.keys = lib.splitString "\n" (builtins.readFile ../../files/ssh.pub);
    };

    system.stateVersion = "24.11";
  };

  hm.home.stateVersion = "24.11";
}
