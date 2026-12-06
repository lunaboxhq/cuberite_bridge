-- The engine this package is tested against: Cuberite's Linux x86_64 build #445 (7 August 2025), pinned by URL
-- and sha256. Cuberite publishes rolling builds (download.cuberite.org always points at the latest successful
-- one), so the pin names the build number in the URL instead.
return {
  name = "cuberite",
  version = "build 445",
  url = "https://builds.cuberite.org/job/linux-x86_64/445/artifact/Cuberite.tar.gz",
  sha256 = "929293822b419c631493d7502b31f3fa04ba82deef82c79c83dea3316d1e2aae",
  file = "Cuberite.tar.gz",
  -- where the test finds Cuberite, under the project's build/ directory (gitignored)
  dir = "build/engine/cuberite-445",
  -- the unpacked server: this directory holds the `Cuberite` program and its Plugins/
  server = "server",
}
