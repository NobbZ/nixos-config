{
  self,
  inputs,
  config,
  lib,
  npins,
  ...
}: let
  cfg = config.nobbz.homeConfigurations;

  enabledCfgs = lib.filterAttrs (_: config: config.enable) cfg;

  configs = builtins.mapAttrs (_: config: config.finalHome) enabledCfgs;

  packages = builtins.attrValues (builtins.mapAttrs (_: config: config.packageModule) enabledCfgs);
in {
  options = {
    nobbz.homeConfigurations = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule ({
        name,
        config,
        ...
      }: {
        options = {
          enable = lib.mkEnableOption "Enable this home configuration." // {default = true;};

          nixpkgs = lib.mkOption {
            type = lib.types.unspecified;
            default = inputs.nixpkgs;
          };

          system = lib.mkOption {type = lib.types.enum ["x86_64-linux" "aarch64-linux" "aarch64-darwin"];};

          username = lib.mkOption {
            type = lib.types.str;
            default = builtins.elemAt (lib.strings.split "@" name) 0;
          };

          hostname = lib.mkOption {
            type = lib.types.str;
            default = builtins.elemAt (lib.strings.split "@" name) 2;
          };

          entryPoint = lib.mkOption {
            type = lib.types.unspecified;
          };

          entryPointCalled = lib.mkOption {
            type = lib.types.unspecified;
            readOnly = true;
          };

          base = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
          };

          homeDirectory = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
          };

          modules = lib.mkOption {
            type = lib.types.listOf lib.types.unspecified;
            default = [];
          };

          finalModules = lib.mkOption {
            type = lib.types.listOf lib.types.unspecified;
            readOnly = true;
          };

          packageName = lib.mkOption {
            type = lib.types.str;
            readOnly = true;
          };

          finalPackage = lib.mkOption {
            type = lib.types.package;
            readOnly = true;
          };

          finalHome = lib.mkOption {
            type = lib.types.unspecified;
            readOnly = true;
          };

          packageModule = lib.mkOption {
            type = lib.types.unspecified;
            readOnly = true;
          };
        };

        config = lib.mkIf config.enable {
          entryPoint = lib.mkDefault "${self}/home/configurations/${config.username}_at_${config.hostname}.nix";
          entryPointCalled = lib.modules.importApply config.entryPoint (inputs // {inherit self;});
          base =
            if lib.strings.hasSuffix "-darwin" config.system
            then "Users"
            else "home";
          homeDirectory = "/${config.base}/${config.username}";

          finalModules =
            [
              config.entryPointCalled
              {home = {inherit (config) username homeDirectory;};}
              {systemd.user.startServices = "sd-switch";}
              {news.display = "silent";}
              # I am using unstable anyway, so every 6 months there will be
              # roughly a week of complaints without this
              {home.enableNixpkgsReleaseCheck = false;}
              inputs.sops-nix.homeManagerModules.sops
            ]
            ++ config.modules
            ++ builtins.attrValues self.homeManagerModules
            ++ builtins.attrValues self.mixedModules;

          packageName = "home/config/${name}";
          finalPackage = config.finalHome.activationPackage;

          packageModule = {${config.system}.${config.packageName} = config.finalPackage;};

          finalHome = inputs.home-manager.lib.homeManagerConfiguration {
            pkgs = config.nixpkgs.legacyPackages.${config.system};
            extraSpecialArgs.npins = npins;
            modules = config.finalModules;
          };
        };
      }));
    };
  };

  config.flake.homeConfigurations = configs;
  config.flake.packages = lib.mkMerge packages;
}
