{ rustPlatform, fetchurl, pkg-config, openssl, sqlite, stdenv }:

# Upstream publishes no Linux archive. Build the same backend and use its
# pinned Lithe SDK to validate the manifest and enumerate executable programs.
rustPlatform.buildRustPackage (final: {
  pname = "lithe-codex";
  version = "0.1.0";
  src = fetchurl {
    name = "lithe-codex-${final.version}.tar.gz";
    url = "https://codeload.github.com/Lithe-IDEA/lithe-ai-plugins/tar.gz/refs/tags/codex-v${final.version}";
    hash = "sha256-/lYnOpefI/xzvZJLNtw26IKe3qEpHmK9fXEw8YvExbs=";
  };
  sourceRoot = "lithe-ai-plugins-codex-v${final.version}/plugins/codex/backend";
  cargoHash = "sha256-N8+PF97BsUetUwVJJ3ZTN+OHovQt83VjzqhQMyv2TGM=";
  nativeBuildInputs = [ pkg-config ];
  buildInputs = [ openssl sqlite ];
  env.CARGO_PROFILE_RELEASE_LTO = "false";
  env.CARGO_PROFILE_RELEASE_CODEGEN_UNITS = "16";

  postPatch = ''
    # Review permission and program changes explicitly on upgrades.
    echo "14e92f5d42ec396b54f75eda1e9bd8f86584ce1988afe846b9a31d8f181e9831  ../io.github.lithe-idea.codex/plugin.json" | sha256sum -c -
    mkdir -p examples
    cat >examples/review.rs <<'RS'
    fn main() {
        let manifest = include_str!("../../io.github.lithe-idea.codex/plugin.json");
        let parsed = serde_json::from_str(manifest).unwrap();
        let plugin = lithe_plugin_manifest::validate_manifest_value(parsed).unwrap();
        println!("{}", serde_json::json!({
            "permissions": plugin.permissions(),
            "approvedPrograms": plugin.programs(),
        }));
    }
    RS
  '';

  postBuild = ''
    cargo run --frozen --release --target ${stdenv.hostPlatform.rust.rustcTarget} --example review > review.json
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/plugin/bin"
    cp -r ../io.github.lithe-idea.codex/. "$out/plugin/"
    cp ../LICENSE "$out/plugin/LICENSE.txt"
    install -m755 target/${stdenv.hostPlatform.rust.rustcTarget}/release/backend "$out/plugin/bin/backend"
    cp review.json "$out/"
    runHook postInstall
  '';
})
