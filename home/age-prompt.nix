{ runCommand, age, go }:
# Use the same age sources and vendored dependencies as the system CLI.
# This program is private to the unlock service, not on the user's PATH.
runCommand "age-terminal-prompt" { nativeBuildInputs = [ go ]; } ''
  export HOME="$TMPDIR" GOCACHE="$TMPDIR/build-cache" GOTOOLCHAIN=local GOPROXY=off
  cp -R ${age.src} source
  cd source
  chmod u+w .
  ln -s ${age.goModules} vendor
  cp -R ${../config/age} prompt
  go test -mod=vendor ./prompt
  go build -mod=vendor -trimpath -ldflags="-s -w" -o "$out/libexec/age-prompt" ./prompt
''
