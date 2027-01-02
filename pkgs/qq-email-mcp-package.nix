{ lib, buildNpmPackage, fetchurl }:
buildNpmPackage {
  pname = "qq-email-mcp";
  version = "0.1.1";
  src = fetchurl {
    url = "https://codeload.github.com/xieningqing/qq-email-mcp/tar.gz/e3b6015077ff3e1c4d69272e1fe67ff596fef613";
    name = "qq-email-mcp-e3b6015077ff3e1c4d69272e1fe67ff596fef613.tar.gz";
    hash = "sha256-Y/J8zVY1D6BfBZnxOXnm0W/KX5h295Xa9nJxDP1Gsx0=";
  };
  patches = [ ./qq-email-mcp-bounds.patch ];
  npmDepsHash = "sha256-EaBfC+nJ8dlDcpYeshNMc9o5wxmoMo+/qq2QhMq3VI4=";
  npmFlags = [ "--ignore-scripts" ];
  npmInstallFlags = [ "--ignore-scripts" ];
  npmRebuildFlags = [ "--ignore-scripts" ];
  postPatch = ''
    # QQ needs IMAP ID before raw LOGIN. ImapFlow 1.7.8 already sends ID first.
    substituteInPlace src/adapters/imap-adapter.ts \
      --replace-fail 'pass: adapterOptions.password' 'pass: adapterOptions.password, loginMethod: "LOGIN"' \
      --replace-fail 'this.client.mailboxOpen(folder)' 'this.client.mailboxOpen(folder, { readOnly: true })'
    # This deployment uses only a SOPS runtime file, not an env secret or fallback keystore.
    substituteInPlace src/security/credentials.ts \
      --replace-fail 'return process.env.QQ_EMAIL_AUTH_CODE ?? null;' 'const file = process.env.QQ_EMAIL_AUTH_CODE_FILE; return file ? (await readFile(file, "utf8")).trim() : null;'
    substituteInPlace src/index.ts \
      --replace-fail '  FallbackCredentialStore,' "" \
      --replace-fail '  LocalCredentialStore,' ""
    grep -Fq 'const credentialStore = new FallbackCredentialStore(' src/index.ts
    sed -i '/const credentialStore = new FallbackCredentialStore(/,/^  );/c\  const credentialStore = new EnvironmentCredentialStore();' src/index.ts
    grep -Fq 'const credentialStore = new EnvironmentCredentialStore();' src/index.ts
  '';
  meta = {
    homepage = "https://github.com/xieningqing/qq-email-mcp";
    license = lib.licenses.mit;
    mainProgram = "qq-email-mcp";
  };
}
