# How to run it, starting from the download:

1. Save the file to `~/Downloads/setup-ubuntu.sh`.

2. Open a terminal and go to that folder:
   ```bash
   cd ~/Downloads
   ```

3. Make it executable:
   ```bash
   chmod +x setup-ubuntu.sh
   ```

4. Run it (don't use `sudo` — it calls `sudo` internally only when needed):
   ```bash
   ./setup-ubuntu.sh
   ```

5. Enter your password when prompted for `sudo` steps. It'll take a few minutes.

6. **When it finishes:** log out and back in (or reboot) so your user's new `docker` group membership takes effect, and open a fresh terminal so `nvm`/`node`/`npm` are on your `PATH`.


# Here's the full list of what `setup-ubuntu.sh` installs, in order:

**System prep**
- Runs `apt-get update && apt-get upgrade` to bring the fresh install fully up to date
- Prerequisite packages: `ca-certificates`, `curl`, `wget`, `git`, `gnupg`, `lsb-release`, `apt-transport-https`, `software-properties-common`, `build-essential`

**Node.js toolchain**
- **NVM** v0.40.5 (Node Version Manager)
- **Node.js** — latest Active LTS release, installed via `nvm install --lts`
- **npm** — bundled automatically with that Node install (no separate step needed)

**Docker**
- Removes any old/conflicting Docker packages first (`docker.io`, `docker-compose`, `podman-docker`, etc.)
- **Docker Engine** (`docker-ce`)
- **Docker CLI** (`docker-ce-cli`)
- **containerd** (`containerd.io`) — the container runtime Docker depends on
- **Docker Buildx plugin** (`docker-buildx-plugin`) — multi-platform image builds
- **Docker Compose plugin** (`docker-compose-plugin`) — gives you the `docker compose` command
- Adds your user to the `docker` group so you don't need `sudo docker ...`
- Enables `docker.service` and `containerd.service` to start on boot

**Editor & browser**
- **Visual Studio Code** (`code`), via Microsoft's official apt repo
- **Google Chrome** (stable channel), via the official `.deb` from Google

At the end it prints the installed version of each tool so you can confirm everything landed correctly.

# A couple of notes worth knowing:

- Docker's official apt repo may not have `resolute`-tagged packages the moment 26.04 machines start showing up in the wild — the script detects that and transparently falls back to the `noble` (24.04) build, which Docker explicitly supports on newer Ubuntu releases.
- `nvm install --lts` grabs whatever Node's current Active LTS line is, so you always get a supported version rather than one hardcoded to become stale.
