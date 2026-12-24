#!/usr/bin/env bash
# Arch Linux UEFI installer. WARNING: erases the selected disk completely.
# Run as root from the official Arch Linux installation ISO.

set -Eeuo pipefail

readonly DOTFILES_REPO="https://github.com/RafaMtF/Arch-Dotfiles.git"
readonly DEFAULT_TIMEZONE="America/Sao_Paulo"
readonly DEFAULT_LOCALE="en_US.UTF-8"
readonly DEFAULT_KEYMAP="us"
readonly EFI_SIZE="+1GiB"
readonly SWAP_SIZE="+8GiB"

DESKTOP=""
DISPLAY_MANAGER=""
TARGET_DISK=""
MOUNTED=0
SWAP_PART=""
SWAP_ENABLED=0
INSTALL_PASSWORD=""

log()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\n\033[1;33mWARNING:\033[0m %s\n' "$*" >&2; }
die()  { printf '\n\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

cleanup() {
    if (( MOUNTED )); then
        log "Unmounting /mnt"
        umount -R /mnt 2>/dev/null || true
    fi
    if (( SWAP_ENABLED )) && [[ -n "$SWAP_PART" ]]; then
        swapoff "$SWAP_PART" 2>/dev/null || true
    fi
}
trap cleanup EXIT

require_environment() {
    [[ $EUID -eq 0 ]] || die "Run this installer as root."
    [[ -f /etc/arch-release ]] || die "Run this from the Arch Linux installation ISO."
    [[ -d /sys/firmware/efi/efivars ]] ||
        die "The live USB must be booted in UEFI mode."
}

disk_parent() {
    local parent
    parent="$(lsblk -ndo PKNAME "$1" 2>/dev/null | head -n1 || true)"
    if [[ -n "$parent" ]]; then printf '/dev/%s\n' "$parent"; else printf '%s\n' "$1"; fi
}

live_boot_disk() {
    local source
    source="$(findmnt -rn -o SOURCE /run/archiso/bootmnt 2>/dev/null | head -n1 || true)"
    [[ "$source" == /dev/* ]] || return 0
    source="${source%%\[*}"
    disk_parent "$source"
}

disk_has_mounts() {
    lsblk -nrpo MOUNTPOINT "$1" 2>/dev/null | grep -q '[^[:space:]]'
}

select_disk() {
    local live_disk disk type size model
    live_disk="$(live_boot_disk)"

    log "Available disks"
    printf '%-16s %-8s %-10s %s\n' "DEVICE" "TYPE" "SIZE" "MODEL"
    while read -r disk type; do
        [[ "$type" == disk ]] || continue
        size="$(lsblk -dnro SIZE "$disk" | xargs)"
        model="$(lsblk -dnro MODEL "$disk" | xargs)"
        printf '%-16s %-8s %-10s %s\n' "$disk" "$type" "$size" "$model"
    done < <(lsblk -dpno NAME,TYPE)

    while true; do
        read -r -p "Whole disk to erase (e.g. /dev/nvme0n1): " TARGET_DISK
        [[ -b "$TARGET_DISK" ]] || { warn "Not a block device."; continue; }
        [[ "$(lsblk -dnro TYPE "$TARGET_DISK")" == disk ]] ||
            { warn "Select the whole disk, not a partition."; continue; }
        if [[ -n "$live_disk" ]] &&
           [[ "$(readlink -f "$TARGET_DISK")" == "$(readlink -f "$live_disk")" ]]; then
            warn "That disk contains the running live USB."
            continue
        fi
        if disk_has_mounts "$TARGET_DISK"; then
            warn "That disk has mounted partitions."
            continue
        fi
        # The layout requires 1 GiB EFI + 8 GiB swap + room for root.
        local disk_bytes
        disk_bytes="$(blockdev --getsize64 "$TARGET_DISK")"
        (( disk_bytes > 10 * 1024 * 1024 * 1024 )) || {
            warn "The selected disk must be larger than 10 GiB for this layout."
            continue
        }
        break
    done

    warn "ALL DATA on $TARGET_DISK will be permanently erased."
    local confirmation
    read -r -p "Type '$TARGET_DISK' to confirm: " confirmation
    [[ "$confirmation" == "$TARGET_DISK" ]] || die "Disk confirmation failed."
}

ask_value() {
    local result
    read -r -p "$1 [$2]: " result
    printf '%s' "${result:-$2}"
}

ask_password() {
    local first second
    while true; do
        read -r -s -p "New user's password: " first; printf '\n'
        read -r -s -p "Confirm password: " second; printf '\n'
        [[ -n "$first" ]] || { warn "Password cannot be empty."; continue; }
        [[ "$first" == "$second" ]] || { warn "Passwords do not match."; continue; }
        INSTALL_PASSWORD="$first"
        unset first second
        break
    done
}

select_desktop() {
    printf '\nDesktop:\n  1) Hyprland\n  2) KDE Plasma\n'
    while true; do
        read -r -p "Choose [1-2]: " choice
        case "$choice" in
            1) DESKTOP=hyprland; return ;;
            2) DESKTOP=plasma; return ;;
            *) warn "Enter 1 or 2." ;;
        esac
    done
}

select_display_manager() {
    printf '\nDisplay manager:\n  1) SDDM\n  2) greetd + tuigreet\n  3) None\n'
    while true; do
        read -r -p "Choose [1-3]: " choice
        case "$choice" in
            1) DISPLAY_MANAGER=sddm; return ;;
            2) DISPLAY_MANAGER=greetd; return ;;
            3) DISPLAY_MANAGER=none; return ;;
            *) warn "Enter 1, 2, or 3." ;;
        esac
    done
}

partition_disk() {
    local efi_part root_part
    if [[ "$TARGET_DISK" =~ [0-9]$ ]]; then
        efi_part="${TARGET_DISK}p1"
        SWAP_PART="${TARGET_DISK}p2"
        root_part="${TARGET_DISK}p3"
    else
        efi_part="${TARGET_DISK}1"
        SWAP_PART="${TARGET_DISK}2"
        root_part="${TARGET_DISK}3"
    fi

    log "Creating GPT and wiping $TARGET_DISK"
    wipefs --all --force "$TARGET_DISK"
    sgdisk --zap-all "$TARGET_DISK"
    sgdisk --clear \
        --new=1:1MiB:"$EFI_SIZE" --typecode=1:EF00 --change-name=1:EFI \
        --new=2:0:"$SWAP_SIZE" --typecode=2:8200 --change-name=2:Swap \
        --new=3:0:0 --typecode=3:8300 --change-name=3:ArchLinux \
        "$TARGET_DISK"
    partprobe "$TARGET_DISK"
    udevadm settle
    sleep 2
    [[ -b "$efi_part" && -b "$SWAP_PART" && -b "$root_part" ]] ||
        die "Partition creation failed. Check that the disk is large enough."

    log "Formatting EFI, swap and root partitions"
    mkfs.fat -F32 "$efi_part"
    mkswap "$SWAP_PART"
    mkfs.ext4 -F "$root_part"

    log "Enabling swap and mounting root/EFI"
    swapon "$SWAP_PART"
    SWAP_ENABLED=1
    mount "$root_part" /mnt
    mkdir -p /mnt/boot
    mount "$efi_part" /mnt/boot
    MOUNTED=1
}

install_base_system() {
    log "Installing base system"
    pacstrap -K /mnt \
        base linux linux-firmware amd-ucode \
        grub efibootmgr e2fsprogs dosfstools \
        sudo networkmanager git

    genfstab -U /mnt > /mnt/etc/fstab
    # Ensure the swap partition is persisted even if genfstab omits active swap.
    local swap_uuid
    swap_uuid="$(blkid -s UUID -o value "$SWAP_PART")"
    grep -qF "UUID=$swap_uuid" /mnt/etc/fstab ||
        printf 'UUID=%s none swap defaults 0 0\n' "$swap_uuid" >> /mnt/etc/fstab
}

configure_chroot() {
    local hostname="$1" username="$2" timezone="$3" locale="$4"
    local keymap="$5" desktop="$6" dm="$7"

    install -d -m 700 /mnt/root
    printf '%s\n' "$INSTALL_PASSWORD" > /mnt/root/.install-user-password
    chmod 600 /mnt/root/.install-user-password

    cat > /mnt/root/configure-system.sh <<'CHROOT'
#!/usr/bin/env bash
set -Eeuo pipefail

readonly DOTFILES_REPO="https://github.com/RafaMtF/Arch-Dotfiles.git"
HOSTNAME="$1"; USERNAME="$2"; TIMEZONE="$3"; LOCALE="$4"
KEYMAP="$5"; DESKTOP="$6"; DISPLAY_MANAGER="$7"

log() { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
die() { printf '\n\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

pacman -Syu --noconfirm

log "Configuring locale, timezone, hostname and keymap"
ln -sf "/usr/share/zoneinfo/$TIMEZONE" /etc/localtime
hwclock --systohc
sed -i "s/^#${LOCALE}/${LOCALE}/" /etc/locale.gen
grep -q "^${LOCALE}" /etc/locale.gen || printf '%s\n' "$LOCALE" >> /etc/locale.gen
locale-gen
printf 'LANG=%s\n' "$LOCALE" > /etc/locale.conf
printf 'KEYMAP=%s\n' "$KEYMAP" > /etc/vconsole.conf
printf '%s\n' "$HOSTNAME" > /etc/hostname
cat > /etc/hosts <<EOF_HOSTS
127.0.0.1 localhost
::1 localhost
127.0.1.1 ${HOSTNAME}.localdomain ${HOSTNAME}
EOF_HOSTS

log "Creating user"
useradd -m -G wheel -s /bin/bash "$USERNAME"
chpasswd < <(printf '%s:' "$USERNAME"; cat /root/.install-user-password)
rm -f /root/.install-user-password
passwd -l root
install -d -m 750 /etc/sudoers.d
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /etc/sudoers.d/10-wheel
chmod 440 /etc/sudoers.d/10-wheel
visudo -cf /etc/sudoers >/dev/null

log "Installing desktop packages"
case "$DESKTOP" in
    hyprland)
        pacman -S --needed --noconfirm \
            hyprland hyprpaper hyprpicker hyprshot waybar rofi kitty dunst \
            cliphist wl-clipboard wireplumber pipewire pipewire-pulse \
            polkit-kde-agent xdg-desktop-portal xdg-desktop-portal-hyprland \
            xdg-desktop-portal-gtk dolphin playerctl brightnessctl libnotify \
            ttf-jetbrains-mono-nerd ttf-sourcecodepro-nerd base-devel

        # hyprqt6engine is an AUR dependency of the repository's Qt theme setting.
        AUR_DIR="/home/$USERNAME/.cache/aur-builds/hyprqt6engine"
        install -d -o "$USERNAME" -g "$USERNAME" "$(dirname "$AUR_DIR")"
        rm -rf "$AUR_DIR"
        runuser -u "$USERNAME" -- git clone \
            https://aur.archlinux.org/hyprqt6engine.git "$AUR_DIR"
        runuser -u "$USERNAME" -- bash -c \
            'cd "$1" && makepkg --syncdeps --noconfirm' _ "$AUR_DIR"
        shopt -s nullglob
        AUR_PACKAGES=("$AUR_DIR"/*.pkg.tar.zst)
        shopt -u nullglob
        ((${#AUR_PACKAGES[@]})) || die "hyprqt6engine build produced no package."
        pacman -U --noconfirm "${AUR_PACKAGES[@]}"

        log "Cloning dotfiles"
        runuser -u "$USERNAME" -- git clone "$DOTFILES_REPO" "/home/$USERNAME/Arch-Dotfiles"
        DOTFILES="/home/$USERNAME/Arch-Dotfiles"
        install -d -o "$USERNAME" -g "$USERNAME" "/home/$USERNAME/.config"
        for directory in hypr waybar rofi kitty dunst; do
            [[ -d "$DOTFILES/$directory" ]] || die "Missing repository directory: $directory"
            ln -sfn "$DOTFILES/$directory" "/home/$USERNAME/.config/$directory"
        done
        [[ -d "$DOTFILES/Wallpapers" ]] &&
            ln -sfn "$DOTFILES/Wallpapers" "/home/$USERNAME/.config/Wallpapers"

        # Replace the old Hyprland polkit service call in the deployed copy.
        AUTOSTART="$DOTFILES/hypr/modules/autostart.lua"
        if [[ -f "$AUTOSTART" ]]; then
            sed -i \
                's/systemctl --user start hyprpolkitagent/systemctl --user start plasma-polkit-agent.service/' \
                "$AUTOSTART"
        fi

        install -d -o "$USERNAME" -g "$USERNAME" "/home/$USERNAME/Pictures/Screenshots"
        chmod +x "$DOTFILES/rofi/rofi-power-menu" \
            "$DOTFILES/rofi/screenshot_menu.sh" \
            "$DOTFILES/waybar/Scripts/cliphist-rofi" \
            "$DOTFILES/waybar/Scripts/toggleSink.sh"
        chown -R "$USERNAME:$USERNAME" "$DOTFILES"
        chown "$USERNAME:$USERNAME" "/home/$USERNAME/.config"
        chown -R "$USERNAME:$USERNAME" "/home/$USERNAME/Pictures"
        ;;
    plasma)
        # Plasma desktop selection installs the plasma package group only.
        pacman -S --needed --noconfirm plasma
        ;;
    *)
        die "Unknown desktop selection: $DESKTOP"
        ;;
esac

log "Configuring display manager"
case "$DISPLAY_MANAGER" in
    sddm)
        pacman -S --needed --noconfirm sddm
        systemctl enable sddm.service
        ;;
    greetd)
        pacman -S --needed --noconfirm greetd tuigreet
        if [[ "$DESKTOP" == hyprland ]]; then SESSION="Hyprland"; else SESSION="startplasma-wayland"; fi
        cat > /etc/greetd/config.toml <<EOF_GREETD
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd ${SESSION}"
user = "greeter"
EOF_GREETD
        systemctl enable greetd.service
        ;;
    none) ;;
    *) die "Unknown display manager selection: $DISPLAY_MANAGER" ;;
esac

systemctl enable NetworkManager.service

log "Installing GRUB for UEFI"
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=ArchLinux --recheck
grub-mkconfig -o /boot/grub/grub.cfg
log "Chroot configuration complete"
CHROOT

    chmod 700 /mnt/root/configure-system.sh
    arch-chroot /mnt /root/configure-system.sh \
        "$hostname" "$username" "$timezone" "$locale" "$keymap" "$desktop" "$dm"
    rm -f /mnt/root/configure-system.sh
}

main() {
    require_environment
    printf '\n====================================\n  Arch Linux UEFI Installer\n====================================\n'
    warn "The selected disk will be completely erased."
    select_desktop
    select_display_manager

    local hostname username timezone locale keymap
    hostname="$(ask_value "Hostname" "archlinux")"
    username="$(ask_value "Username" "user")"
    timezone="$(ask_value "Timezone" "$DEFAULT_TIMEZONE")"
    locale="$(ask_value "Locale" "$DEFAULT_LOCALE")"
    keymap="$(ask_value "Console keymap" "$DEFAULT_KEYMAP")"

    [[ "$hostname" =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || die "Invalid hostname."
    [[ "$username" =~ ^[a-z_][a-z0-9_-]*[$]?$ ]] || die "Invalid username."
    ask_password
    select_disk

    log "Installation summary"
    printf 'Disk: %s\nDesktop: %s\nDisplay manager: %s\nHostname: %s\nUser: %s\nTimezone: %s\nLocale: %s\nKeymap: %s\nSwap: 8 GiB\n' \
        "$TARGET_DISK" "$DESKTOP" "$DISPLAY_MANAGER" "$hostname" "$username" \
        "$timezone" "$locale" "$keymap"
    local confirmation
    read -r -p "Type YES to start the installation: " confirmation
    [[ "$confirmation" == YES ]] || die "Installation cancelled."

    partition_disk
    install_base_system
    configure_chroot "$hostname" "$username" "$timezone" "$locale" \
        "$keymap" "$DESKTOP" "$DISPLAY_MANAGER"

    log "Installation complete. Unmounting target."
    sync
    umount -R /mnt
    MOUNTED=0
    if (( SWAP_ENABLED )); then
        swapoff "$SWAP_PART"
        SWAP_ENABLED=0
    fi
    printf '\nRemove the installation USB and reboot.\n'
}

main "$@"
