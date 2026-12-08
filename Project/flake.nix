{
  description = "CubeMeet development environment (minimal default shell; agent tooling in the optional `tools` shell)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          beam = pkgs.beamPackages;
          chromium = pkgs.lib.getExe pkgs.chromium;

          mixHomeHook = ''
            export MIX_HOME="$PWD/.nix/mix"
            export HEX_HOME="$PWD/.nix/hex"
            export PATH="$MIX_HOME/escripts:$PATH"
            mkdir -p "$MIX_HOME" "$HEX_HOME"
          '';

          dbStart = pkgs.writeShellApplication {
            name = "phoenix-db-start";
            runtimeInputs = [
              pkgs.postgresql
              pkgs.coreutils
            ];
            text = ''
              export PGDATA="''${PGDATA:-$PWD/.data/postgres}"
              export PGPORT="''${PGPORT:-5432}"
              socket_dir="$PWD/.data/postgres-socket"
              mkdir -p "$PGDATA" "$socket_dir"
              if [ ! -f "$PGDATA/PG_VERSION" ]; then
                initdb --username=postgres --auth=trust --no-locale --encoding=UTF8
              fi
              if ! pg_ctl status >/dev/null 2>&1; then
                pg_ctl -l "$PGDATA/server.log" -o "-h 127.0.0.1 -p $PGPORT -k \"$socket_dir\"" start
              fi
            '';
          };

          dbStop = pkgs.writeShellApplication {
            name = "phoenix-db-stop";
            runtimeInputs = [ pkgs.postgresql ];
            text = ''
              export PGDATA="''${PGDATA:-$PWD/.data/postgres}"
              if pg_ctl status >/dev/null 2>&1; then
                pg_ctl -m fast stop
              fi
            '';
          };

          # Optional shell preserving the previous OpenCode agent tooling
          # (opencode, Node, Chromium, PostgreSQL helpers). The CubeMeet app
          # itself never requires it; see README/implementation plan notes.
          toolsShell =
            extras:
            pkgs.mkShell {
              packages =
                [
                  beam.erlang
                  beam.elixir
                  pkgs.opencode
                  pkgs.nodejs_24
                  pkgs.chromium
                  pkgs.postgresql
                  pkgs.git
                  pkgs.ripgrep
                  pkgs.jq
                  pkgs.curl
                  pkgs.gnumake
                  pkgs.gcc
                  pkgs.pkg-config
                  pkgs.openssl
                  pkgs.inotify-tools
                  dbStart
                  dbStop
                ]
                ++ extras;

              CHROMIUM_EXECUTABLE_PATH = chromium;
              PLAYWRIGHT_MCP_EXECUTABLE_PATH = chromium;
              PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
              PUPPETEER_EXECUTABLE_PATH = chromium;
              PUPPETEER_SKIP_DOWNLOAD = "true";
              CHROME_PATH = chromium;
              FONTCONFIG_FILE = pkgs.makeFontsConf {
                fontDirectories = [
                  pkgs.dejavu_fonts
                  pkgs.liberation_ttf
                ];
              };

            shellHook =
              mixHomeHook
              + ''
                  export PATH="${pkgs.opencode}/bin:$PATH"
                  export PGDATA="$PWD/.data/postgres"
                  export PGHOST=127.0.0.1
                  export PGPORT="''${PGPORT:-5432}"
                  export PGUSER=postgres
                  mkdir -p "$PWD/.data"
                  printf '%s\n' 'OpenCode agent tooling shell (Node/Chromium/Postgres helpers).'
                '';
            };
        in
        {
          # Minimal default shell required by the CubeMeet assignment §4:
          # BEAM + Elixir, SQLite (NIF compilation + sqlite3 CLI), git, curl,
          # native build tools and jq. No Node, PostgreSQL or Docker.
          default = pkgs.mkShell {
            packages = [
              beam.erlang
              beam.elixir
              pkgs.sqlite
              pkgs.git
              pkgs.curl
              pkgs.jq
              pkgs.stdenv.cc
              pkgs.gnumake
              pkgs.pkg-config
            ];

            shellHook = mixHomeHook + ''
              mkdir -p "$PWD/.data"
            '';
          };

          tools = toolsShell [ ];
        }
      );
    };
}
