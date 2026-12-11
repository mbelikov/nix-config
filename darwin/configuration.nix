# ============================================================================
# darwin/configuration.nix - Main Darwin System Configuration
# ============================================================================
#
# This file contains the core nix-darwin configuration including:
# - Nix settings and features
# - System-wide packages
# - Homebrew integration
# - System services
#
# SYNTAX NOTE: This is a Nix function that takes { config, pkgs, ... } as input
# and returns an attribute set { ... } with configuration options.
#
# ============================================================================

{ config, pkgs, userConfig, lib, ... }:

{

  # ==========================================================================
  # NIX SETTINGS
  # ==========================================================================
  # Configure the Nix package manager itself

  # Allow only Terraform (unfree) from nixpkgs
  nixpkgs.config.allowUnfreePredicate = pkg:
    builtins.elem (lib.getName pkg) [
      "terraform"
    ];

  # ==========================================================================
  # OVERLAYS - Local Packages Not In nixpkgs
  # ==========================================================================
  # An overlay extends the package set, making our own derivations available
  # as regular `pkgs.<name>` attributes.
  #
  # WHY DECLARE IT HERE AND NOT IN home/default.nix?
  # flake.nix sets `home-manager.useGlobalPkgs = true`, which means
  # home-manager reuses THIS module's `pkgs` instead of building its own.
  # Setting `nixpkgs.overlays` inside a home-manager module is therefore
  # unsupported (it warns today and will become a hard error).
  #
  # The upside of that same rule: declaring the overlay once here makes the
  # package visible to BOTH `environment.systemPackages` below AND
  # `home.packages` in home/default.nix.
  #
  # NOTE: paths are relative to THIS file, hence the leading `../`.

  nixpkgs.overlays = [
    (final: prev: {
      # bashup/mdsh - not in nixpkgs or Homebrew; see the file for why the
      # attribute is NOT called plain `mdsh` (nixpkgs already has one).
      mdsh-bashup = final.callPackage ../pkgs/mdsh-bashup.nix { };
    })
  ];

  nix.enable = true;

  nix.settings = {
    # Enable experimental features (required for flakes)
    experimental-features = "nix-command flakes";
    ssl-cert-file = "/etc/ssl/cert.pem";
  };

  # Optimize storage by hard-linking identical files
  nix.optimise.automatic = true;

  # ==========================================================================
  # NIX-DARWIN SETTINGS
  # ==========================================================================

  # Enable Touch ID for sudo authentication
  # This allows you to use your fingerprint instead of typing password for sudo
  security.pam.services.sudo_local.touchIdAuth = true;

  # ==========================================================================
  # SYSTEM PACKAGES
  # ==========================================================================
  # Packages installed system-wide (available to all users)
  #
  # HOW TO FIND PACKAGES:
  # - Search online: https://search.nixos.org/packages
  # - Command line: nix search nixpkgs <package-name>
  # - Example: nix search nixpkgs htop
  #
  # NOTE: User-specific packages should go in home/default.nix instead

  environment.systemPackages = with pkgs; [
    # Essential tools
    vim           # Text editor (always good to have)
    git           # Version control
    curl          # HTTP client
    wget          # File downloader

    # System monitoring
    htop          # Interactive process viewer

    # Development tools (basic set - more in modules/development.nix)
    jq            # JSON processor
  ];

  # ==========================================================================
  # HOMEBREW INTEGRATION
  # ==========================================================================
  # nix-darwin can manage Homebrew declaratively!
  #
  # WHY USE HOMEBREW WITH NIX?
  # - Some macOS apps aren't available in nixpkgs
  # - Some apps work better when installed via Homebrew
  # - GUI applications (casks) are often easier via Homebrew
  #
  # IMPORTANT: You need to install Homebrew first:
  # /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

  homebrew = {
    enable = true;

    # Update Homebrew and packages during nix-darwin activation
    onActivation = {
      autoUpdate = true;      # Update Homebrew itself
      upgrade = true;         # Upgrade all packages
      cleanup = "zap";        # Remove unlisted packages and old versions

      # Homebrew >=4.x refuses `brew bundle --cleanup` unless one of
      # --force / --force-cleanup / $HOMEBREW_ASK is given. nix-darwin
      # doesn't add it automatically, so pass it through here. Without
      # this, activation fails at the "Homebrew bundle..." step.
      extraFlags = [ "--force" ];

      # HOMEBREW_BUNDLE_CASK_SKIP is an official Homebrew variable, listed in
      # `man brew` and `brew bundle install --help` and read by Bundle::Skipper.
      # Docs: https://docs.brew.sh/Manpage#bundle-subcommand
      # It takes a space-separated list of entry names, matched against the
      # names exactly as written in the Brewfile. That is why the fully
      # qualified name is used below rather than the short token
      # "meeting-transcriber". See the cask's entry in the `casks` list below
      # for the full explanation of why this skip is needed.
      extraEnv = {
        HOMEBREW_BUNDLE_CASK_SKIP = "pasrom/meeting-transcriber/meeting-transcriber";
      };
    };

    # ========================================================================
    # HOMEBREW TAPS
    # ========================================================================
    # Taps are third-party repositories for Homebrew
    # Add taps here if you need packages from non-standard sources

    taps = [
      # Example: "homebrew/cask-fonts"

      # Homebrew 6.0 turned on HOMEBREW_REQUIRE_TAP_TRUST by default: it
      # refuses to load formulae/casks from non-official taps unless they are
      # trusted, which would abort activation. Interactively that is
      # `brew trust --tap <name>`; `trusted = true` is the declarative
      # equivalent (it emits `trusted: true` in the generated Brewfile), so a
      # fresh machine works unattended.

      # Meeting Transcriber (local, on-device meeting transcription).
      # Standard tap naming, so the repo is pasrom/homebrew-meeting-transcriber.
      {
        name = "pasrom/meeting-transcriber";
        trusted = true;
      }

      # OpenOats (local dictation / transcription). The repo is NOT named
      # `homebrew-openoats`, so the clone URL has to be spelled out.
      {
        name = "yazinsai/openoats";
        clone_target = "https://github.com/yazinsai/OpenOats";
        trusted = true;
      }

      # oMLX (MLX-based local LLM inference server). The formula lives inside
      # the main repo, not a separate `homebrew-omlx` repo, so the clone URL
      # has to be spelled out.
      {
        name = "jundot/omlx";
        clone_target = "https://github.com/jundot/omlx";
        trusted = true;
      }
    ];

    # ========================================================================
    # HOMEBREW PACKAGES (CLI tools)
    # ========================================================================
    # Command-line tools installed via Homebrew
    # Use this for tools not available or problematic in nixpkgs

    brews = [
      # Development tools
      "maven"       # Java build tool
      "ant"         # Java build tool
      "docker-compose" # Compose v2 plugin for the docker CLI
      "docker"        # Docker CLI only (engine is colima, see home/default.nix)
      "docker-buildx" # BuildKit builder plugin for the docker CLI
      "kotlin"
      "python"
      "node"        # Node.js runtime + npm (for global CLIs like cline)
      "opencode"    # AI coding agent TUI
      "plantuml"    # UML diagram generator
      "sevenzip"    # 7-Zip archiver (formula is "sevenzip", not "7zip")
      "gitlab-ci-local"
      "libpq"       # Postgres C API & client tools like pg_dump, psql etc.
      "ansible"     # IT automation / config management

      # Shell tools
      "autoenv"     # Per-directory shell environments
      "fzf"         # Fuzzy finder
      "shellcheck"  # Static analysis and lint tool, for (ba)sh scripts

      # System utilities
      "knock"       # A port-knocking implementation
      "mactop"      # macOS activity monitor
      "mole"        # Mac cleaner and optimizer
      "yap"         # Mac CLI for on-device speech transcription

      # File managers
      "mc"
      "yazi"        # Simple and fast file manager written in Rust

      # AI/ML
      {
        # oMLX: MLX-based local LLM inference server for Apple Silicon (OpenAI-compatible API)
        # with-grammar: xgrammar for structured output; needed by models with custom
        # tokenizer code (e.g. Qwen4). Pulls torch (~2 GB).
        # NOTE: brew bundle does NOT reinstall an already-installed formula when
        # args change; after changing args run once by hand:
        #   brew reinstall jundot/omlx/omlx --with-<option>
        name = "jundot/omlx/omlx";
        args = [ "with-grammar" ];
      }
    ];

    # ========================================================================
    # HOMEBREW CASKS (GUI Applications)
    # ========================================================================
    # GUI applications installed via Homebrew Cask
    # This is often the best way to install macOS applications

    casks = [
      # Development
      "visual-studio-code"  # VSCode
      "iterm2"              # Terminal emulator
      "intellij-idea"
      "zed"
      "claude-code"
      "claude"
      "opencode-desktop"
      "drawio"
      "meld"                # Visual diff and merge tool (cask, not a formula)

      # Utilities
      "hammerspoon"         # Automation tool
      "keepassxc"           # Cross-platform Password Manager
      "keystore-explorer"   # GUI replacement for the Java command-line utilities keytool and jarsigner
      "monitorcontrol"      # Monitor brightness control

      # Kubernetes tools
      "lens"                # Kubernetes IDE

      # Virtualization
#      "parallels"           # Parallels Desktop

      # AI/ML
      "lm-studio"           # Local LLM runner

      # System monitoring
      "istat-menus"         # System monitor

      # File managers
      "far2l"               # Port of the FAR Manager v2 to nix

      # Transcription (ready-to-use tools; see also uv/ffmpeg in home/default.nix)
      # The first two come from the third-party taps declared above and are
      # fully qualified so the Brewfile is unambiguous.
      # NOTE: the pasrom/meeting-transcriber tap ships BOTH a Formula and a
      # Cask named "meeting-transcriber". The Formula is HEAD-only and points
      # at the private repo pasrom/Transcriber, so `brew bundle`'s prefetch
      # can resolve the bare name to the Formula and fail with
      # "could not read Username for 'https://github.com'", aborting the
      # whole bundle. Workaround (two parts): (a) `onActivation.extraEnv`
      # sets HOMEBREW_BUNDLE_CASK_SKIP for this entry so `brew bundle` skips
      # it entirely — `cleanup = "zap"` still protects the installed app
      # because cleanup's kept-cask list ignores the skip; (b) `nix-rebuild`
      # in home/default.nix pre-upgrades it via `brew upgrade --cask` since
      # bundle no longer will. Revert both if the tap removes/renames the
      # Formula; see upstream issue on pasrom/homebrew-meeting-transcriber.
      "pasrom/meeting-transcriber/meeting-transcriber"  # Meeting transcription
      "yazinsai/openoats/openoats"                      # OpenOats dictation
      "muesli"                                          # Local-first dictation & meeting transcription
    ];

    # ========================================================================
    # MAC APP STORE APPLICATIONS
    # ========================================================================
    # Install apps from Mac App Store using mas (Mac App Store CLI)
    #
    # HOW TO FIND APP IDs:
    # 1. Install mas: brew install mas
    # 2. Search: mas search "App Name"
    # 3. Or find in URL: https://apps.apple.com/app/id<NUMBER>

    masApps = {
      # Example: "Xcode" = 497799835;
    };
  };

  # ==========================================================================
  # SYSTEM DEFAULTS
  # ==========================================================================
  # Basic system settings (more detailed settings in darwin/system.nix)

  system = {
    # Tell nix-darwin which user to apply user-scoped options to
    primaryUser = userConfig.user.username;
    # macOS system version - this should match your target macOS version
    # Check with: sw_vers
    stateVersion = 5;

    defaults = {
      # Disable "Are you sure you want to open this application?" dialog
      LaunchServices.LSQuarantine = false;
    };
  };

  # ==========================================================================
  # PROGRAMS
  # ==========================================================================
  # Enable and configure system programs

  programs = {
    # zsh is the default shell on macOS
    zsh.enable = true;
  };

  # ==========================================================================
  # FONTS
  # ==========================================================================
  # Install fonts system-wide
  #
  # HOW TO FIND FONTS:
  # - Search: https://search.nixos.org/packages?query=font
  # - Many fonts are in pkgs like: pkgs.fira-code, pkgs.jetbrains-mono

  fonts.packages = with pkgs; [
    # Example fonts (uncomment to enable)
    # fira-code
    # jetbrains-mono
    # (nerdfonts.override { fonts = [ "FiraCode" "JetBrainsMono" ]; })
  ];

  # ==========================================================================
  # USERS
  # ==========================================================================
  # User account configuration from user-config.nix

  users.users.${userConfig.user.username} = {
    name = userConfig.user.username;
    home = "/Users/${userConfig.user.username}";
  };

}
