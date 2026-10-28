# buildozer on NixOS, with the Android SDK and NDK from nixpkgs: the ones
# buildozer downloads can't run here.
#   nix-shell android_support/nix/shell.nix --run android_support/nix/build.sh
# `--arg c-toxcore PATH` takes a local checkout.
{
  c-toxcore ? builtins.fetchGit {
    url = "https://github.com/TokTok/c-toxcore";
    rev = "844cd6156236b66ee65f0a3ecea46502b1d31474";
    submodules = true;
  },
}:
let
  android = import ((c-toxcore.outPath or c-toxcore) + "/other/android") { };
  inherit (android) pkgs;
in
android.shell {
  platformVersions = [ "36" ];
  buildToolsVersions = [ "34.0.0" "35.0.0" "36.0.0" ];
  packages = with pkgs; [
    (python3.withPackages (p: [ p.fonttools ])) git zip unzip gnumake gcc autoconf
    automake libtool pkg-config cmake ninja patch which gettext perl
    zlib openssl libffi bzip2 xz sqlite ncurses readline
  ];
}
