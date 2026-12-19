#!/bin/bash


# VARS
OS=UNKNOWN #Linux, MacOS
DISTRO=UNKNOWN #Debian, RedHat, Gentoo, Arch or None
INSTALLCMD=UNKNOWN # APT; YUM; PACMAN; EMERGE
ANSIBLEPARAMS="" # Parameters passed to ansible
AMIOP=UNKNOWN #TRUE; FALSE


###################################################  BASE ###################################################
logmsg() {
    if [ ! -n "$3" ]; then
        GREEN='\033[0;32m'
        RED='\033[0;31m'
        ORANGE='\033[0;33m'
        Underlined='\e[4m'
        NC='\033[0m' # No Color

        case "$1" in
           INFO)
                    echo -e -n "${GREEN}[$1 ]${NC} - "
                    ;;
            WARN)
                    echo -e -n "${ORANGE}[$1 ]${NC} - "
                    ;;
            ERROR)
                    echo -e -n "${RED}[$1]${NC} - "
                    ;;
            *)
                    echo -e -n "${Underlined}[$1]${NC} - "
                    ;;
        esac

        prompt="$2"
        echo -e $prompt
    fi

    fileLogEntry=${prompt//\\033[0m}
    echo $(date) - $fileLogEntry >> HomeMaker.log
}

displayAsciiDisclaimer() {
    echo "██████╗  █████╗  ██████╗ ██████╗    ████████╗███████╗ ██████╗██╗  ██╗"
    echo "██╔══██╗██╔══██╗██╔════╝██╔═══██╗   ╚══██╔══╝██╔════╝██╔════╝██║  ██║"
    echo "██║  ██║███████║██║     ██║   ██║█████╗██║   █████╗  ██║     ███████║"
    echo "██║  ██║██╔══██║██║     ██║   ██║╚════╝██║   ██╔══╝  ██║     ██╔══██║"
    echo "██████╔╝██║  ██║╚██████╗╚██████╔╝      ██║   ███████╗╚██████╗██║  ██║"
    echo "╚═════╝ ╚═╝  ╚═╝ ╚═════╝ ╚═════╝       ╚═╝   ╚══════╝ ╚═════╝╚═╝  ╚═╝ "
    logmsg "INFO" "${NC} DACO-TECH - My HomeMaker Started!"
}

amIop(){
    logmsg "INFO" "${NC} Detecting User Level"
    if [ "$EUID" -ne 0 ]
    then 
        AMIOP=false
        logmsg "INFO" "${NC} User does not have root permissions!"
    else
        AMIOP=true
        logmsg "INFO" "${NC} User have root permissions!"
    fi
}

# Installs Homebrew (or Linuxbrew on Linux) if it isn't already present, then
# makes sure `brew` is on PATH for the rest of this run and for future shells
# (the official installer only wires this up automatically on macOS).
installHomebrew() {
    # Make Homebrew fully non-interactive (no "press y/RETURN to continue" prompts)
    export NONINTERACTIVE=1
    export HOMEBREW_NO_ENV_HINTS=1
    export HOMEBREW_NO_INSTALL_CLEANUP=1
    export HOMEBREW_NO_AUTO_UPDATE=1

    if ! [ -x "$(command -v brew)" ];
    then
        logmsg "WARN" "${NC} HomeBrew not installed... installing..."
        NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/master/install.sh)"
        logmsg "INFO" "${NC} HomeBrew installed! (check log above)"
    else
        logmsg "INFO" "${NC} HomeBrew already installed!"
    fi

    for BREW_BIN in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew;
    do
        if [ -x "$BREW_BIN" ];
        then
            eval "$("$BREW_BIN" shellenv)"

            SHELL_PROFILE="$HOME/.profile"
            [ -n "$ZSH_VERSION" ] && SHELL_PROFILE="$HOME/.zprofile"
            if ! grep -qs "brew shellenv" "$SHELL_PROFILE" 2>/dev/null;
            then
                logmsg "INFO" "${NC} Adding Homebrew to PATH in $SHELL_PROFILE"
                echo "eval \"\$(${BREW_BIN} shellenv)\"" >> "$SHELL_PROFILE"
            fi
            break
        fi
    done

    command -v brew >/dev/null 2>&1 || { echo >&2 "HomeBrew is required but it's not installed. Aborting."; exit 1; }
}

envDetector(){
    logmsg "INFO" "${NC} Detecting Environment"
    case "$(uname -s)" in
    Darwin)
        OS=MacOS
        DISTRO=none
        INSTALLCMD="brew install"
        if ! [ -x "$(command -v clang)" ];
        then
            logmsg "WARN" "${NC} xcode cli tools not installed... installing..."

            xcode-select --install
            logmsg "INFO" "${NC} xcode cli tools installing! Please rerun this script after install!"
            exit 0

        fi

        installHomebrew
    ;;
    Linux)
        OS=Linux
        if [ -n "$(command -v apt-get)" ];
        then
            INSTALLCMD="sudo apt-get -y --allow-unauthenticated install"
            DISTRO=Debian
        elif [ -n "$(command -v apt)" ];
        then
            INSTALLCMD="sudo apt -f install"
            DISTRO=Debian
        elif [ -n "$(command -v dnf)" ];
        then
            INSTALLCMD="sudo dnf -y"
            DISTRO=RedHat
        elif [ -n "$(command -v yum)" ];
        then
            INSTALLCMD="sudo yum -y"
            DISTRO=RedHat

        elif [ -n "$(command -v pacman)" ];
        then
            INSTALLCMD="sudo pacman -S "
            DISTRO=Arch
        elif [ -n "$(command -v yay)" ];
        then
            INSTALLCMD="sudo yay -S"
            DISTRO=Arch
        elif [ -n "$(command -v emerge)" ];
        then
            INSTALLCMD="sudo emerge"
            DISTRO=Gentoo
        fi

        # Homebrew on Linux ("Linuxbrew") needs a C compiler toolchain plus a
        # few small utilities to build formulae from source - install those
        # with the native package manager first, then bootstrap Homebrew
        # itself, which is used afterwards (via the project Brewfile) to
        # install everything else.
        logmsg "INFO" "${NC} Installing Homebrew build prerequisites..."
        case "$DISTRO" in
            Debian)
                sudo apt-get -y update
                sudo apt-get -y --allow-unauthenticated install build-essential procps curl file git
            ;;
            RedHat)
                sudo yum groupinstall -y 'Development Tools'
                sudo yum install -y procps-ng curl file git
            ;;
            Arch)
                sudo pacman -Sy --noconfirm --needed base-devel procps-ng curl file git
            ;;
            *)
                logmsg "WARN" "${NC} Unknown/unsupported distro for Homebrew prerequisites, assuming they are already present..."
            ;;
        esac

        installHomebrew
    ;;
    CYGWIN*|MINGW32*|MSYS*)
        logmsg "WARN" "${NC} Detected MS Windows - Please run the installWindows.bat script ..."
        exit 1
    ;;
    *)
        logmsg "ERROR" "${NC} Detected other OS - Nothing to do..."
        exit 1
    ;;
  esac
  logmsg "INFO" "${NC} Detected OS: $OS; Detected Distribution: $DISTRO;"
  logmsg "INFO" "${NC} Install Command: $INSTALLCMD <PACKAGE>"

}

checkSudo(){
    logmsg "INFO" "${NC} Checking sudo/become configuration..."
    # Invalidate any cached sudo timestamp first: earlier commands in this
    # script (e.g. the ZSH permissions fix) may have already authenticated
    # and cached credentials for this terminal, which would make "sudo -n"
    # succeed even though passwordless (NOPASSWD) sudo isn't really
    # configured. That cache isn't shared with Ansible's own sudo
    # invocation, so we must test for true NOPASSWD sudo, not a stale cache.
    sudo -k
    if sudo -n true 2>/dev/null;
    then
        # Passwordless sudo already configured (e.g. NOPASSWD in sudoers) - no
        # need to prompt for a become password.
        logmsg "INFO" "${NC} Passwordless sudo already configured, skipping --ask-become-pass"
        ANSIBLEPARAMS=""
    else
        # Sudo exists but needs a password (or hasn't been used yet in this
        # session) - ask ansible-playbook to prompt for it.
        logmsg "INFO" "${NC} Sudo requires a password, will prompt for the become password"
        ANSIBLEPARAMS="--ask-become-pass"
    fi
}

configureSudo(){
    logmsg "INFO" "${NC} Checking passwordless sudo configuration..."
    sudo -k
    if sudo -n true 2>/dev/null;
    then
        logmsg "INFO" "${NC} Passwordless sudo already configured, nothing to do!"
        return
    fi

    logmsg "WARN" "${NC} Passwordless sudo not configured. Enter your password once below to set it up (avoids repeated prompts for the rest of this run):"
    if ! sudo -v;
    then
        logmsg "ERROR" "${NC} Could not validate sudo credentials, will fall back to asking for a password later where needed."
        return
    fi

    SUDOERS_FILE="/etc/sudoers.d/myhomemaker-$(whoami)"
    SUDOERS_LINE="$(whoami) ALL=(ALL) NOPASSWD: ALL"
    TMP_SUDOERS_FILE="$(mktemp)"
    echo "$SUDOERS_LINE" > "$TMP_SUDOERS_FILE"

    if sudo visudo -cf "$TMP_SUDOERS_FILE" > /dev/null 2>&1;
    then
        sudo install -m 440 "$TMP_SUDOERS_FILE" "$SUDOERS_FILE"
        logmsg "INFO" "${NC} Passwordless sudo configured ($SUDOERS_FILE)."
    else
        logmsg "ERROR" "${NC} Generated sudoers entry failed validation, skipping (will fall back to asking for a password later)."
    fi
    rm -f "$TMP_SUDOERS_FILE"
}

endinstall(){
    case "$(uname -s)" in
        Darwin)
        ;;
        Linux)
            chsh -s $(which zsh)
        ;;
    esac
}


installTool() {
  case "$(uname -s)" in
    Darwin)
        

        if brew ls --versions $1 > /dev/null; then
            # The package is installed
            logmsg "INFO" "${NC} $1 already installed!"
        else
            # The package is not installed
            logmsg "INFO" "${NC} Installing $1" 
            ${INSTALLCMD[@]} $1
        fi
    ;;
    Linux)
        INSTALLED=false
        if [ $DISTRO = "Arch" ];
        then
            if pacman -Qs $1 > /dev/null ; then
                INSTALLED=false
            else
                INSTALLED=true
            fi
        elif [ $DISTRO = "Debian" ];
        then 
            if [ -n "$(command -v dpkg-query)" ];
            then
                if [ $(dpkg-query -W -f='${Status}' $1 2>/dev/null | grep -c "ok installed") -eq 0 ];
                then
                    INSTALLED=true
                fi
            fi
        fi
        

        if ${INSTALLED} == false
        then
            ${INSTALLCMD[@]} $1
            logmsg "INFO" "${NC} $1 installation terminated (check log above)!"
        else
            logmsg "INFO" "${NC} $1 already installed..."
        fi
    ;;
  esac
}

###################################################  PREPARE ###################################################


installReq(){
    installTool git
    installTool curl
    installTool python
    installTool ansible

    ## Test
    command -v git >/dev/null 2>&1 || { echo >&2 "git is required but it's not installed. Aborting."; exit 1; }
    command -v curl >/dev/null 2>&1 || { echo >&2 "curl is required but it's not installed. Aborting."; exit 1; }
    #command -v python3 >/dev/null 2>&1 || { echo >&2 "python is required but it's not installed. Aborting."; exit 1; }
    if ! command -v python3 &> /dev/null
    then
        echo "python is required but it's not installed. Aborting."
        exit 1
    fi

    mkdir -p ~/go/bin

}

installAnsible(){
    if [ -n "$(command -v ansible)" ];
    then
        logmsg "INFO" "${NC} ansible already installed..."
    elif [ -n "$(command -v brew)" ];
    then
        # Homebrew (bootstrapped in envDetector) ships ansible on both macOS
        # and Linux, so prefer it over the old per-distro PPA/yum dance.
        logmsg "INFO" "${NC} Installing ansible via Homebrew..."
        brew install ansible
    else
        if [ "${OS}" == "MacOS" ];
        then
            installTool ansible
        else
            if [ $DISTRO = "Debian" ];
            then 
                sudo apt-add-repository ppa:ansible/ansible
                installTool ansible
            else
                installTool ansible
            fi
            if [ $DISTRO = "RedHat" ];
            then 
                sudo yum install ansible zsh util-linux-ng
            fi
        fi  
    fi

    ## Test
    command -v ansible >/dev/null 2>&1 || { echo >&2 "ansible is required but it's not installed. Aborting."; exit 1; }

}

downloadRepo(){
    mkdir ~/.myhomemaker && cd ~/.myhomemaker
    logmsg "INFO" "${NC} Download Repo..."

    if [ -d "myHomeMaker" ]; 
    then
        logmsg "INFO" "${NC} Repo directory exists, updating..."

        cd myHomeMaker
        git reset --hard
        git clean -f -d
        git clean -f -x -d
        git clean -fxd :/ 
        # Use fetch + hard reset instead of `git pull` so this still updates
        # correctly even if the remote's history was rewritten (e.g. a
        # force-push), which would otherwise make a plain `git pull` fail
        # with "divergent branches" and silently leave this clone stale.
        git fetch origin
        git reset --hard origin/master
        cd ..
    else
        logmsg "INFO" "${NC} Repo directory does not exist, downloading..."
        git clone https://github.com/daco-tech/myHomeMaker
    fi
    cd myHomeMaker
    # HEAD^ doesn't exist right after a squashed/shallow history, so guard
    # this informational diff instead of letting it print a fatal git error.
    git rev-parse --verify -q HEAD^ >/dev/null && git --no-pager diff HEAD^..HEAD
    cd ..
    logmsg "INFO" "${NC} Repo Updated!"
}

###################################################  RUN BREW BUNDLE ###################################################

runBrewBundle(){
    if ! command -v brew >/dev/null 2>&1;
    then
        logmsg "WARN" "${NC} Homebrew is missing; installing it before processing the Brewfile..."
        installHomebrew
    fi
    command -v brew >/dev/null 2>&1 || { echo >&2 "Homebrew is required to process the Brewfile. Aborting."; exit 1; }

    logmsg "INFO" "${NC} Installing/updating apps via Homebrew (brew bundle)..."
    export NONINTERACTIVE=1
    export HOMEBREW_NO_ENV_HINTS=1
    export HOMEBREW_NO_INSTALL_CLEANUP=1

    brew update
    # clipaste replaced clipboard screenshots with a file path; remove it if
    # a previous run installed it.
    if [ "$(uname -s)" = "Darwin" ] && brew list --formula clipaste >/dev/null 2>&1;
    then
        brew services stop clipaste >/dev/null 2>&1 || true
        brew uninstall --force clipaste || true
        brew untap hqhq1025/clipaste >/dev/null 2>&1 || true
    fi
    # Vault, splash and whichllm are explicitly declared in Brewfile
    # from third-party taps. Homebrew 7+ requires non-official formulae to be
    # trusted before brew bundle can load them; trust only the formulae we use.
    if brew help trust >/dev/null 2>&1;
    then
        brew trust --formula hashicorp/tap/vault || return 1
        brew trust --formula a2aproject/a2a-cli/a2a || return 1
        if [ "$(uname -s)" = "Darwin" ];
        then
            brew trust --formula incoai/tap/splash || return 1
            if [ "$(uname -m)" = "arm64" ];
            then
                brew trust --formula andyyyy64/whichllm/whichllm || return 1
            fi
        fi
    fi
    source "myHomeMaker/scripts/prepare-nightscout.sh" || return 1
    prepareNightscoutApp || return 1
    brew bundle --file="myHomeMaker/Brewfile" || return 1
    if brew list --formula --versions azure-cli >/dev/null 2>&1;
    then
        logmsg "INFO" "${NC} Removing Azure CLI (no longer part of this setup)..."
        brew uninstall azure-cli
    fi
    brew upgrade
    if [ "${OS}" == "MacOS" ];
    then
        # Homebrew casks only exist on macOS.
        brew upgrade --cask --greedy --force
    fi
    brew cleanup --prune=all
    logmsg "INFO" "${NC} Homebrew apps installed/updated! (check log above)"

    if [ "${OS}" != "MacOS" ];
    then
        return
    fi

    if brew list --cask --versions alt-tab >/dev/null 2>&1;
    then
        logmsg "INFO" "${NC} Removing AltTab (no longer part of this setup)..."
        brew uninstall --cask alt-tab
        osascript -e 'tell application "System Events" to if exists login item "AltTab" then delete login item "AltTab"'
    fi

    if [ -d "/Applications/VSCodium.app" ];
    then
        logmsg "INFO" "${NC} Removing VSCodium (replaced by Visual Studio Code)..."
        brew uninstall --cask --force vscodium
    fi

}

###################################################  RUN PLAYBOOK ###################################################

runPlaybooks(){
    if [ -d "/usr/local/share/zsh" ]; then
        logmsg "INFO" "Fix ZSH permissions..."
        sudo chown -R $(whoami) /usr/local/share/zsh /usr/local/share/zsh/site-functions
        chmod u+w /usr/local/share/zsh /usr/local/share/zsh/site-functions
    fi

    checkSudo

    logmsg "INFO" "${NC} Running Playbooks..."
    cd myHomeMaker/ansible
    ansible-playbook ${ANSIBLEPARAMS[@]} playbook.yml || return 1
    cd ..
}

## Execute
cd ~/
displayAsciiDisclaimer
envDetector
amIop
configureSudo
installReq
installAnsible
downloadRepo
runBrewBundle || exit 1
runPlaybooks || exit 1
endinstall

exit 0
