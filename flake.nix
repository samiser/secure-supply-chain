{
  description = "whoami web service with verifiable supply chain";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = {nixpkgs, ...}: let
    pkgs = nixpkgs.legacyPackages.x86_64-linux;

    whoami = pkgs.stdenv.mkDerivation {
      pname = "whoami";
      version = "0.0.0";
      src = ./.;

      nativeBuildInputs = [
        pkgs.zig
        pkgs.zig.hook
      ];

      zigBuildFlags = ["-Dtarget=x86_64-linux-musl"];
    };
  in {
    packages.x86_64-linux = {
      default = whoami;

      docker = pkgs.dockerTools.buildLayeredImage {
        name = "whoami";
        tag = "latest";
        contents = [whoami];
        config = {
          Cmd = ["/bin/whoami"];
          ExposedPorts = {"8080/tcp" = {};};
        };
      };
    };
  };
}
