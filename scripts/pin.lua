-- The engine this package is tested against, pinned by URL and sha256. Cuberite publishes rolling builds
-- (download.cuberite.org always points at the latest successful one), so each pin names a build number in the URL
-- instead. `systems` has one entry per operating system (`@std.env.os`). Windows has none: its builds come from
-- AppVeyor, whose artifacts expire, so they cannot be pinned.
return {
  name = "cuberite",
  systems = {
    linux = {
      version = "build 445", -- Linux x86_64, 7 August 2025
      url = "https://builds.cuberite.org/job/linux-x86_64/445/artifact/Cuberite.tar.gz",
      sha256 = "929293822b419c631493d7502b31f3fa04ba82deef82c79c83dea3316d1e2aae",
      file = "Cuberite.tar.gz",
      -- where the test finds Cuberite, under the project's build/ directory (gitignored)
      dir = "build/engine/cuberite-445",
    },
    macos = {
      version = "darwin build 576", -- macOS x86_64 (arm64 Macs run it through Rosetta)
      url = "https://builds.cuberite.org/job/darwin-x86_64/576/artifact/Cuberite.tar.gz",
      sha256 = "27b4115c6ba5c7599847c24ef67ba81c6d3e93bdfd167afbd3cc0b167df67f40",
      file = "Cuberite.tar.gz",
      dir = "build/engine/cuberite-darwin-576",
    },
  },
  -- the unpacked server: this directory holds the `Cuberite` program and its Plugins/
  server = "server",
}
