# My Home Maker Tool

## TLDR; 

Requirement:

Mac Setup:

```bash
xcode-select --install
bash -c "$(curl -H 'Cache-Control: no-cache' -fsSL https://raw.githubusercontent.com/daco-tech/myHomeMaker/master/configure.sh)"
bash -c "$(curl -H 'Cache-Control: no-cache' -fsSL https://raw.githubusercontent.com/daco-tech/myHomeMaker/master/installLinuxMac.sh)"
```

Linux Setup:

```bash
bash -c "$(curl -H 'Cache-Control: no-cache' -fsSL https://raw.githubusercontent.com/daco-tech/myHomeMaker/master/configure.sh)"
bash -c "$(curl -H 'Cache-Control: no-cache' -fsSL https://raw.githubusercontent.com/daco-tech/myHomeMaker/master/installLinuxMac.sh)"
```

Close all open terminal windows, and re-open to run the command:

```bash
config
```

To update your setup to the last app versions just run:

```bash
update
```

## Development status

### General Use Functions

- [x] LogLine formater to add colors to this execution (function: logmsg)
- [x] Say Hello (function: displayAsciiDisclaimer)

### Before start using Ansible


- [x] Fill Global Vars about environment (function: envDetector)
- [x] Check if root is needed (function: amIop)
- [x] Create the basic requirements installation tool (function: installTool)
- [x] Install Requirements (Git, Curl, Python) (function: installReq)
- [x] Install Ansible (function: installAnsible)
- [x] Check if requirements are met to start (Test @installReq & @installAnsible )
- [x] Clone Repo (function: downloadRepo)
- [x] Install/update every Homebrew-managed app via `brew bundle` (function: runBrewBundle)

### Ansible Playbooks Setups

- [x] InstallLinuxSpecific
- [x] InstallMacSpecific
- [x] InstallGenericApps
- [x] Configure terminal and zsh settings
- [x] Install fonts
- [x] Install and configure vscode
- [x] Install Docker and Docker-Compose
- [x] Install Terraform
- [x] Install Vargrant
- [x] Install Packer
- [x] Install and configure AWS Cloud CLI tool
- [x] Install and configure Azure Cloud CLI tool
- [x] ConfigureDotFiles (zshrc)
- [x] Install Kubernetes tools [Kubectl (Mac), Kubectx, etc]
- [x] Install Kubernetes tools (Kubectl linux)


## Global Apps

Cross-platform CLI tools (macOS + Linux) are declared once in the root
[`Brewfile`](./Brewfile) and installed by the shell scripts themselves -
`installLinuxMac.sh`/`installVM.sh` bootstrap Homebrew (using Homebrew on
Linux, "Linuxbrew", if it isn't already present) and then run
`brew bundle --file=Brewfile` (function: `runBrewBundle`) *before* Ansible
ever runs. This keeps Ansible focused on configuration rather than package
management, and means `update` (which just re-runs `installLinuxMac.sh`)
always re-applies the Brewfile too.

Vault is installed from the explicitly declared `hashicorp/tap`. On Homebrew
versions with formula trust enforcement, `runBrewBundle` trusts only the
third-party formulae this repo declares (`hashicorp/tap/vault` and
`andyyyy64/whichllm/whichllm`) before applying the Brewfile, so `update` can
install them without requiring a separate manual Homebrew command.

macOS-only GUI apps and fonts (Homebrew casks) live in the same `Brewfile`,
guarded by an `if OS.mac?` block, since Homebrew casks aren't available on
Linux. That block also declares the default set of VS Code extensions
(installed via `brew bundle`'s `vscode` entries, using the `code` CLI shim
from the `visual-studio-code` cask). The old VSCodium-cask removal and
AltTab uninstall also run after `brew bundle` from the same shell-script
step (macOS only).

MQTT Explorer is installed from the Mac App Store via `mas` in the Brewfile:
the Homebrew cask was disabled because it fails Gatekeeper checks. Sign in to
the Mac App Store on each Mac before running the setup or `update` command.

### Nightscout menu bar (macOS)

On every setup or `update`, Homebrew installs/updates
[gabe565/nightscout-menu-bar](https://github.com/gabe565/nightscout-menu-bar)
from `gabe565/tap`. Unlike the native App Store app, it supports API-secret
authentication. The `nightscout-menubar` Ansible role configures
`https://nightscout.danielcosta.pt`, stores the credential in the app's macOS
Keychain entry, and launches the app. Existing display preferences are preserved;
the app restarts only when the managed URL or credential changes.

**One-time setup on each Mac:** run `bash configure.sh` and enter your Nightscout
API secret at the hidden prompt. It is saved in
`~/.config/myhomemaker/nightscout-api-key` with owner-only permissions, outside
the disposable checkout used by `update`. Alternatively, create just that file
without running the other configuration steps (run this snippet in Bash):

```bash
mkdir -p ~/.config/myhomemaker
chmod 700 ~/.config/myhomemaker
IFS= read -r -s -p 'Nightscout API secret: ' nightscout_key; echo
(umask 077; printf '%s' "$nightscout_key" > ~/.config/myhomemaker/nightscout-api-key)
chmod 600 ~/.config/myhomemaker/nightscout-api-key
unset nightscout_key
update
```

You can also supply `NIGHTSCOUT_API_KEY` in the environment. Later updates reuse
the Keychain credential even without the source file. Secrets are not committed
or printed in Ansible output. On first launch, macOS may ask you to allow the app
to access its Keychain entry. Enable **Start on login** in the app if desired.

If the native App Store app is already installed, setup preserves it at
`~/Applications/Nightscout Menu Bar (App Store).app` before installing the new app,
leaving its preferences intact. Disable the old app's login item if enabled.
The upstream Homebrew cask removes the new app's quarantine attribute because
it is not notarized. This integration is macOS-only; Linux setup is unchanged.

On Apple Silicon Macs, the Brewfile also installs Ollama, `llama.cpp`, and
MLX-LM for local model inference using Metal/MLX acceleration. These are
runtimes only; models are downloaded on demand. For example, run
`ollama run <model>` to download and start a model with Ollama. Start its
background service at login with `brew services start ollama` if desired.

[whichllm](https://github.com/Andyyyy64/whichllm) is installed alongside them
from the `andyyyy64/whichllm` tap. It inspects the GPU, RAM, and memory
bandwidth, then ranks the local models that fit and how fast they should run:
`whichllm` prints the table, and `whichllm run` downloads the top pick and
opens a chat with it. The upstream Homebrew formula only ships Apple Silicon
wheels; on Linux, install it with `uv tool install whichllm` (the Brewfile
already installs `uv`).

On macOS, the Brewfile installs `pngpaste`. (clipaste is intentionally not
installed: it turned clipboard screenshots into file paths.)
The generated `.zshrc` also defines a `clipimg` helper that saves the clipboard
image with `pngpaste` and stages its file path on the clipboard.

The [A2A CLI](https://github.com/a2aproject/a2a-cli) (`a2a`) is installed from
the `a2aproject/a2a-cli` tap, and an Ansible role writes its user-level config
plus a small bridge that exposes the LiteLLM gateway (the same one opencode
uses) as an A2A agent:

- `~/.config/a2a-cli/config.yaml` — the `a2a` CLI defaults.
- `~/.config/a2a-cli/litellm.env` — LiteLLM `LITELLM_BASE_URL` /
  `LITELLM_API_KEY` / `LITELLM_MODEL` (written once, mode `0600`, never
  overwritten by later `update` runs).
- `~/.config/a2a-cli/bin/a2a-litellm` — stdin → LiteLLM
  `chat/completions` → stdout, for use with `a2a server --exec`.

Set your LiteLLM API key (default `a2a_litellm_model: smart`) before first use,
either with `--extra-vars "a2a_litellm_api_key=sk-..."` or by editing
`~/.config/a2a-cli/litellm.env`. Then serve your LiteLLM models as an A2A agent
and message them:

```bash
a2a server --exec "$HOME/.config/a2a-cli/bin/a2a-litellm" --name "LiteLLM" --port 8080
a2a send -a http://127.0.0.1:8080 "Hello, what can you do?"
```

[Mistral Vibe](https://github.com/mistralai/mistral-vibe) (`vibe`) is installed
from the homebrew-core `mistral-vibe` formula (macOS + Linux), and the
`mistral-vibe` Ansible role writes its user-level configuration:

- `~/.vibe/config.toml` — OTel tracing to the self-hosted Arize Phoenix
  (`monitor.ai.danielcosta.pt`), theme, commit-signature preference, and the
  `litellm-router` / `hindsight_vibe` MCP servers. **Overwritten on every
  `update`** so this repo stays the source of truth; secrets are referenced
  via env vars, never stored in this file. The auto-learned bash approval
  allowlist is intentionally not managed (machine-specific history; Vibe
  re-learns it with use).
- `~/.vibe/.env` — the `LITELLM_ROUTER_API_KEY` / `LITELLM_HINDSIGHT_API_KEY`
  secrets (written once, mode `0600`, never overwritten by later `update`
  runs).

Set the API keys before first use, either via the `LITELLM_ROUTER_API_KEY` /
`LITELLM_HINDSIGHT_API_KEY` environment variables, with
`--extra-vars "vibe_litellm_router_api_key=... vibe_litellm_hindsight_api_key=..."`,
or by editing `~/.vibe/.env` afterwards. The generated `.zshrc` also wraps
the `vibe` command so `--yolo` (auto-approve all tool calls) is always
appended.

Anything with no Homebrew formula/cask (native GUI apps, system fonts,
distro package-manager-only tools) is still installed via Ansible using the
native package manager - see `install_debian_linux_packages` /
`install_arch_linux_aur_packages` / `install_linux_packages` in
**playbook.yml**.

### Slidev presentations

Setup and `update` install Node.js through Homebrew and install or update the
global Slidev CLI with npm on macOS and Linux. Each presentation can require
its own versions, themes, and add-ons; install those in the presentation
directory using its package manager and lockfile. For example:

```bash
cd /path/to/NEBULA-Presentations
npm ci
npx slidev Nebula-2026-kickoff.md
```

`npx` uses the project's Slidev version when installed. Other presentation
features, such as PDF export, may require additional project dependencies.

## Personal Configuration (One time Setup Option)
- [x] Copy SSH Keys
- [x] Configure Personal Git Settings
- [ ] Configure Kubernetes local settings
- [ ] Configure Azure
- [ ] Configure AWS



# Credits:

- Ansible Package Install Role base: https://github.com/brentwg/ansible-role-packages
- Ansible Mac Homebrew install base: https://github.com/adamchainz/mac-ansible/blob/master/roles/adam_mac/tasks/installs.yml
- Joplin Linux install Role base: https://github.com/thisdwhitley/ansible-role-joplin
- VSCode Ansible Role: https://github.com/gantsign/ansible-role-visual-studio-code
- ZSH Configuration and Installation: https://github.com/gantsign/ansible-role-oh-my-zsh
- Nerdfonts Ansible Role: https://github.com/drew-kun/ansible-nerdfonts
