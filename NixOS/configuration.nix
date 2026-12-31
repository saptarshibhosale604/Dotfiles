# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, pkgs, ... }:

{
  imports =
    [ # Include the results of the hardware scan.
      /etc/nixos/hardware-configuration.nix
    ];

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  networking.hostName = "nixos"; # Define your hostname.
  # networking.wireless.enable = true;  # Enables wireless support via wpa_supplicant.

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  # Enable networking
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "Asia/Kolkata";

  # Select internationalisation properties.
  i18n.defaultLocale = "en_US.UTF-8";

  i18n.extraLocaleSettings = {
    LC_ADDRESS = "en_IN";
    LC_IDENTIFICATION = "en_IN";
    LC_MEASUREMENT = "en_IN";
    LC_MONETARY = "en_IN";
    LC_NAME = "en_IN";
    LC_NUMERIC = "en_IN";
    LC_PAPER = "en_IN";
    LC_TELEPHONE = "en_IN";
    LC_TIME = "en_IN";
  };

  hardware.bluetooth = {
    enable = true;
    powerOnBoot = true;
  };

  services.blueman.enable = true;

  # Enable the X11 windowing system.
  services.xserver.enable = true;

  # Enable the XFCE Desktop Environment.
  services.xserver.displayManager.lightdm.enable = true;
  services.xserver.desktopManager.xfce.enable = true;

  fonts.packages = with pkgs; [
    nerd-fonts.jetbrains-mono
  ];

  # Add i3 windo manager + basic companion tools
  services.xserver.windowManager.i3 = {
    enable = true;
    extraPackages = with pkgs; [
        rofi           # modern launcher (replaces dmenu)
        dmenu          # fallback / compatibility
        i3status       # default bar backend
        i3lock         # screen lock
        xss-lock       # idle/lock hook
        feh            # wallpaper setter
        flameshot      # screenshots (optional)
        pavucontrol    # audio mixer
        polkit_gnome   # auth prompts for GUI/mount actions
        dunst          # notifications
    ];
  };

  programs.i3lock.enable = true;

  # Reverse touchpad scroll direction (disable natural scrolling)
  services.xserver.libinput = {
    enable = true;
    touchpad = {
      naturalScrolling = true;
      tapping = true;
    };
  };

  # Configure keymap in X11
  services.xserver.xkb = {
    layout = "us";
    variant = "";
  };

  # Enable CUPS to print documents.
  services.printing.enable = true;

  # Enable sound with pipewire.
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    # If you want to use JACK applications, uncomment this
    # jack.enable = true;
  };

  # Enable touchpad support (enabled default in most desktopManager).
  # services.libinput.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users."ssblinux" = {
    isNormalUser = true;
    description = "ssbLinux";
    extraGroups = [ "networkmanager" "wheel" ];
    shell = pkgs.zsh;
    packages = with pkgs; [
    #  thunderbird
    ];
  };

  # Install firefox.
  programs.firefox.enable = true;

  # Enable zsh as a valid shell
  programs.zsh.enable = true;

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  documentation = {
    enable = true;
    doc.enable = false;
    dev.enable = false;
    man.enable = true;
    info.enable = false;
    nixos.enable = false;
  };

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    (pkgs.vim-full.customize {
      name = "vim";
      vimrcConfig = {
	customRC = ''
          if filereadable(expand("~/.vimrc"))
            source ~/.vimrc
          endif
        '';
        packages.myVimPackage = with pkgs.vimPlugins; {
          start = [
            vim-markdown
            tabular # optional companion recommended by vim-markdown
          ];
        };
      };
    })
    brave
    fastfetch
    (lib.getBin python312) # or: python312.out
    git
    kitty          # modern GPU-accelerated terminal
    picom          # compositor (transparency, shadows, vsync)
    clipmenu       # X11 clipboard history manager
    xclip          # X11 clipboard injection
    wl-clipboard   # Wayland clipboard tools (works on X11 too)
    brightnessctl  # hardware brightness control
    playerctl      # media player control (play/pause/next)
    btop           # process viewer (modern htop)
    zoxide         # smart cd
    fzf            # fuzzy finder
    rofi-power-menu # power menu (logout/reboot/shutdown)
    libreoffice
    google-chrome
    jq
    cloudflared
    bibata-cursors
    xorg.xsetroot
  #   wget
  ];

  # Global Xcursor & GTK cursor defaults
  environment.variables = {
    XCURSOR_THEME = "Bibata-Modern-Ice";
    XCURSOR_SIZE = "24";
  };

  # Ensure X11 / LightDM / i3 session initializes with Bibata-Modern-Ice
  services.xserver.displayManager.sessionCommands = ''
    ${pkgs.xorg.xsetroot}/bin/xsetroot -xcf /run/current-system/sw/share/icons/Bibata-Modern-Ice/cursors/left_ptr 24 2>/dev/null || true
  '';

  # Default GTK3 cursor configuration (for Thunar, Brave, etc.)
  environment.etc."xdg/gtk-3.0/settings.ini".text = ''
    [Settings]
    gtk-cursor-theme-name=Bibata-Modern-Ice
    gtk-cursor-theme-size=24
  '';


  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.11"; # Did you read the comment?

}
