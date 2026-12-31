{ buildNpmPackage, callPackage, lib }:
let
  source = (callPackage ../_sources/generated.nix { }).mcp-excalidraw;
in
buildNpmPackage {
  inherit (source) pname src;
  version = lib.removePrefix "v" source.version;
  npmDepsHash = "sha256-xAIUi3GQ1WvnVxFpTNf/VGYKww1UIusoA82x52wM1ao=";

  # The canvas has no authentication. Only accept browser requests from
  # our own origin, including WebSocket upgrades. CLI requests have no Origin.
  postPatch = ''
    substituteInPlace src/server.ts \
      --replace-fail 'const wss = new WebSocketServer({ server });' '
        function localRequest(headers: import("http").IncomingHttpHeaders) {
          const host = "127.0.0.1:" + PORT;
          return headers.host === host &&
            (!headers.origin || headers.origin === "http://" + host);
        }
        const wss = new WebSocketServer({
          server, verifyClient: ({ req }: { req: import("http").IncomingMessage }) => localRequest(req.headers)
        });' \
      --replace-fail 'app.use(cors());' '
        app.use((req, res, next) => {
          if (!localRequest(req.headers)) return res.sendStatus(403);
          res.setHeader("X-Frame-Options", "DENY");
          next();
        });'
    # CLI commands run in arbitrary projects, whose .env files are unrelated.
    substituteInPlace src/server.ts src/core/config.ts --replace-fail 'dotenv.config();' ""
    substituteInPlace frontend/index.html \
      --replace-fail 'Excalidraw POC - Backend API Integration</title>' 'Excalidraw · Local Board</title>
        <script>
          const boardName = new URLSearchParams(location.search).get("board")
          if (boardName) document.title = boardName + " · Excalidraw"
        </script>' \
      --replace-fail '<head>' '<head><script>window.EXCALIDRAW_ASSET_PATH = "/assets/"</script>'
  '';

  # The font endpoint serves these from a development dependency pruned by npm.
  preInstall = ''
    mkdir -p dist/assets
    cp -r node_modules/@excalidraw/excalidraw/dist/prod/fonts dist/assets/
  '';
}
