#!/usr/bin/bash

#
# Arch Linux Installation
#
# You are currently running a Bash install script for Arch Linux.
#
# Ensure this script used on either a VM or a fresh install of Arch Linux before you decide to use it.
#
# The decisions made for this script are primarily for an opinionated installation and configuration of a single boot Arch Linux install.
#
# I personally don't need to be careful of a separate boot (like Windows), and so this script could damage or wipe any existing operating systems on the chosen disks.
#
# It aims to be minimal and efficient, requiring as little user input as possible to achieve an installation that I would typically use.
#
#
# Checklist (based on Arch wiki guide)
# - Encryption Option (Disk formatting option)
# - Bootloader (probably just Grub)
#
# After the last step, reboot. From there, the user can run the config setup script (or run it from here as an option)
#

main() {
  echo "You are currently running a Bash install script for Arch Linux."
  echo "Ensure this system is either a VM or a fresh install of Arch Linux before you decide to use it."
  echo "The decisions made for this script are primarily for an opinionated installation and configuration of a single boot Arch Linux install."
  echo "It aims to be minimal and efficient, requiring minimal user input where possible except for vital setup such as disk partitioning and formatting."
  echo "You can quit out at most user prompts, or you could simply press Control + c"

  echo
  echo "Installation Options:"
  echo "1) Manual"
  echo "2) Auto"
  echo "3) Exit (No Install)"

  read -p "Selection: " -r selection
  case $selection in
    [1]* ) manual_setup; return;;
    [2]* ) auto_setup; return;;
    * ) echo "Exiting installer"; return 0;;
  esac
}

# Based on my typical hardware, setup, and locale needs
# Could be changed in the future but these are my defaults and what I would typically do during setup
# Could make encryption be optional, but will make it a default
#
# Some settings require user input due to security reasons
#
auto_setup() {
  # pre root setup
  setup_disk_formatting
  setup_internet

  setup_root
  arch-chroot /mnt
  cd /mnt || exit
  configure_pacman

  # system configuration
  echo "TwoFace" > /mnt/etc/hostname
  setup_user_details
  setup_package_configs
  arch-chroot /mnt localectl set-keymap uk
  arch-chroot /mnt localectl set-locale LANG=en_GB.utf-8
  arch-chroot /mnt timedatectl set-timezone Etc/GMT
  generate_fstab

  arch-chroot /mnt systemctl enable NetworkManager

  cd ../ || exit
}

manual_setup() {
  # setup checking vars
  #
  # ps: forgive this awful code I will need to write for all these checks
  
  # Pre Root Setup
  disk_formatted=" "
  internet_setup=" "

  all_complete=false

  while true; do
    if [ "$disk_formatted" = "/" ] && [ "$internet_setup" = "/" ]; then
      all_complete=true
    fi

    echo "Initial Setup Options:"
    echo "1) Disk Formatting [$disk_formatted]"
    echo "2) Internet [$internet_setup]"
    if [ $all_complete = true ]; then
      echo "3) Proceed to system configuration" 
    else
      echo "3) Proceed to system configuration [Not Available]" 
    fi

    read -p "Choose an option (Control + c if you want to exit installer): " -r selection
    case $selection in
      [1]* ) setup_disk_formatting && disk_formatted="/";;
      [2]* ) setup_internet && internet_setup="/";;
      [3]* ) 
          if [ $all_complete = true ]; then
            setup_root
            arch-chroot /mnt
            cd /mnt || exit
            configure_pacman
            break
          else 
            echo "Please complete the rest of the setup before continuing."
          fi ;;
      * ) echo "Select appropriate option";;
    esac
  done

  # Post Root Setup
  locale_setup=" "
  keymap_setup=" "
  package_setup=" "
  hostname_setup=" "
  user_details_setup=" "
  timezone_setup=" "

  all_complete=false

  while true; do
    if [ "$locale_setup" = "/" ] && [ "$keymap_setup" = "/" ] && [ "$package_setup" = "/" ] && [ "$user_details_setup" = "/" ] && [ "$hostname_setup" = "/" ] && [ "$timezone_setup" = "/" ]; then
      all_complete=true
    fi

    echo "System Setup Options:"
    echo "1) Locale [$locale_setup]"
    echo "2) Keymap [$keymap_setup]"
    echo "3) Package Setup [$package_setup]"
    echo "4) Hostname [$hostname_setup]"
    echo "5) User Details [$user_details_setup]"
    echo "6) Timezone [$timezone_setup]"
    if [ $all_complete = true ]; then
      echo "7) Finish Installation" 
    else
      echo "7) Finish Installation [Not Available]" 
    fi

    read -p "Choose an option (Control + c if you want to exit installer): " -r selection
    case $selection in
      [1]* ) setup_locale && locale_setup="/";;
      [2]* ) setup_keymap && keymap_setup="/";;
      [3]* ) setup_package_configs && package_setup="/";;
      [4]* ) setup_hostname && hostname_setup="/";;
      [5]* ) setup_user_details && user_details_setup="/";;
      [6]* ) setup_timezone && timezone_setup="/";;
      [7]* ) 
        if [ $all_complete = true ]; then
          generate_fstab
          arch-chroot /mnt systemctl enable NetworkManager
          echo "Installation complete, run reboot and boot into your install."
          cd ../ || exit
          break
        else
          echo "Please complete the rest of the setup before continuing."
        fi
        ;;
      * ) echo "Select appropriate option";;
    esac
  done
}

# need to look into further, as proper way of setting up timezone requires a symlink to /usr/share/zoneinfo/* file into /etc/timezone, followed by hwclock --systohc command
setup_timezone() {
  current_timezone=$(timedatectl | grep "Time zone" | awk -F ':' '{print $2}' | awk '{print $1}')

  echo "Timezone setting..."
  echo

  read -p "Is the current timezone '$current_timezone' correct? (y/N): " -r answer
  if [ "$answer" = "Y" ] || [ "$answer" = "y" ]; then
    return
  else
    echo "Current timezone not correct, listing valid options"
  fi

  while true; do
    read -p "Do you want to see the list of timezones? (y/N): " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      echo "Listing timezone options"
      echo "Use Up / Down arrows to scroll, press 'q' to exit"
      timedatectl list-timezones | less
    fi

    read -p "Enter the desired timezone (case sensitive): " -r selected_timezone
    in_list=$(timedatectl list-timezones | grep -Fxq "$selected_timezone" && echo 1 || echo 0)
    if [ "$in_list" -eq 1 ]; then
      echo "Valid timezone selected"
      arch-chroot /mnt timedatectl set-timezone "$selected_timezone"
    fi

    current_timezone=$(timedatectl | grep "Time zone" | awk -F ':' '{print $2}' | awk '{print $1}')
    read -p "Is the current timezone '$current_timezone' correct? (y/N): " -r answer
    if [ "$answer" = "Y" ] || [ "$answer" = "y" ]; then
      break
    fi
  done
}

setup_keymap() {
  current_keymap=$(localectl | grep "VC Keymap" | awk -F ': ' '{print $2}')

  echo "Keymap setting..."
  echo

  read -p "Is the current keymap '$current_keymap' correct? (y/N): " -r answer
  if [ "$answer" = "Y" ] || [ "$answer" = "y" ]; then
    return
  else
    echo "Current keymap not correct, listing valid options"
  fi

  while true; do
    read -p "Do you want to see the list of keymaps? (y/N): " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      echo "Listing valid keymaps"
      echo "Use Up / Down arrows to scroll, press 'q' to exit"
      localectl list-keymaps | less
    fi

    read -p "Enter the desired keymap (case sensitive): " -r selected_keymap
    in_list=$(localectl list-keymaps | grep -Fxq "$selected_keymap" && echo 1 || echo 0)
    if [ "$in_list" -eq 1 ]; then
      echo "Valid keymap selected"
      echo "KEYMAP=$selected_keymap" > /mnt/etc/vconsole.conf
      arch-chroot /mnt localectl set-keymap "$selected_keymap"
    else
      echo "Invalid keymap entered, try again"
    fi

    current_keymap=$(localectl | grep "VC Keymap" | awk -F ': ' '{print $2}')
    read -p "Is the current keymap '$current_keymap' correct? (y/N): " -r answer
    if [ "$answer" = "Y" ] || [ "$answer" = "y" ]; then
      return
    fi
  done
}

# requires arch-chroot into arch install first
setup_locale() {
  current_locale=$(localectl | grep "System Locale" | awk -F ': ' '{print $2}')

  echo "Locale setting..."
  echo

  read -p "Is the current locale '$current_locale' correct? (y/N): " -r answer
  if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
    return
  fi

  while true; do
    read -p "Do you want to see the list of locales? (y/N): " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      echo "Listing locales options"
      echo "Use Up / Down arrows to scroll, press 'q' to exit"
      localectl list-locales | less
    fi

    read -p "Enter the desired locale (case sensitive): " -r selected_locale
    in_list=$(localectl list-locales | grep -Fxq "$selected_locale" && echo 1 || echo 0)
    if [ "$in_list" -eq 1 ]; then
      echo "Valid locale selected"
      sed -i "s/#$selected_locale/$selected_locale/g" /mnt/etc/locale.gen
      arch-chroot /mnt locale-gen
      echo "LANG=$selected_locale" > /mnt/etc/locale.conf
      arch-chroot /mnt localectl set-locale "$selected_locale"
    else
      echo "Invalid locale entered, try again"
    fi

    current_locale=$(localectl | grep "System Locale" | awk -F ': ' '{print $2}')
    read -p "Is the current locale '$current_locale' correct? (y/N): " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      return
    fi
  done
}

# User Input Required
#
# doesn't handle functions like partition labelling and etc (use a tool like Gparted for in the future)
setup_disk_formatting() {
  echo "Disk Formatting"
  echo "Listing disks"
  lsblk -d
  
  # partitioning
  while true; do
    read -p "Enter the disk you want to partition (case sensitive): " -r selected_disk
    echo "This step may be manual and daunting, but should be straight forward when you understand cfdisk and the general partition layout of a disk."
    echo "A layout example looks like this:"
    echo "- 1GB/1G EFI System Partition for bootloader."
    echo "- Minimum 4GB/4G Swap Partition, if hibernation is required set it equal to the amount of memory you have."
    echo "- The rest of the space can just be used for Linux partition space, you can split it however you want if data separation / organisation is needed."
    echo "Make sure to remember selecting 'Write' before quitting out of cfdisk."

    in_list=$(lsblk -r -d | awk '{print $1}' | grep -Fxq "$selected_disk" && echo 1 || echo 0)
    if [ "$in_list" -eq 1 ]; then
      echo "Valid disk selected"
      echo "Opening cfdisk..."
      cfdisk "/dev/$selected_disk"
    else
      echo "Invalid disk entered, try again"
      read -p "Would you like to see all your disks again? (y/N): " -r answer
      if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
        lsblk -d
      fi
    fi

    read -p "Have you finished partitioning your disk (y/N)? " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      break;
    fi
  done

  echo "Listing disk partitions"
  lsblk

  # normal formatting
  while true; do
    read -p "Enter the partition you want to mount, indicated by the type 'part' (case sensitive): " -r selected_disk
    in_list=$(lsblk -r | awk '{print $1}' | grep -Fxq "$selected_disk" && echo 1 || echo 0)

    if [ "$in_list" -eq 1 ]; then
      echo "Valid partition selected"

      while true; do
        echo
        echo "File System Options:"
        echo "1) Ext4"
        echo "2) Btrfs"
        echo "3) Swap Partition"
        echo "4) Fat32"
        echo

        read -p "Which file system do you want to format this partition into? " -r answer
        case $answer in
          [1]* ) mkfs.ext4 "/dev/$selected_disk"; break;;
          [2]* ) mkfs.btrfs "/dev/$selected_disk"; break;;
          [3]* ) mkswap "/dev/$selected_disk"; break;;
          [4]* ) mkfs.fat -F 32 "/dev/$selected_disk"; break;;
          * ) echo "Invalid format, try again";;
        esac
      done
    else
      echo "Invalid disk entered, try again"
      read -p "Would you like to see all your disks and partitions again? (y/N): " -r answer
      if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
        lsblk
      fi
    fi

    echo "Current partitions made to disks"
    lsblk

    read -p "Have you finished formatting your disks (y/N)? " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      break;
    fi
  done

  echo "Mounting partitions"
  lsblk

  # 6 = type, 8 = fstype, 9 = path
  while IFS= read -r partition; do
    itemtype=$(echo "$partition" | awk -F '[ ]' '{print $6}')
    fstype=$(echo "$partition" | awk -F '[ ]' '{print $8}')
    path=$(echo "$partition" | awk -F '[ ]' '{print $9}')

    # will assume any vfat partitions are meant for the bootloader
    if [ "$itemtype" = 'part' ] || [ "$itemtype" = 'crypt' ]; then
      if [ "$fstype" = 'ext4' ] || [ "$fstype" = 'btrfs' ]; then
        mount "$path" /mnt
      elif [ "$fstype" = 'vfat' ]; then
        mkdir -p /mnt/boot
        mount "$path" /mnt/boot
      elif [ "$fstype" = 'swap' ]; then
        swapon "$path" /mnt
      elif [ "$fstype" = 'crypto_LUKS' ]; then
        echo "LUKS not supported yet"
      fi
    fi
  done <<< "$(lsblk -r -i -n -o +FSTYPE,PATH)"
}

configure_pacman() {
  echo "Adjusting settings based on CPU core count"
  echo "Also making more opinionated settings"

  thread_count=$(cat /proc/cpuinfo | grep -m 1 siblings | awk -F ': ' '{print $2}')

  # first, adjust parallel downloads to make full use of devices thread count
  # should speed up download speed, assuming internet is also fast
  sed -i "s/^#*ParallelDownloads = .*/ParallelDownloads = $thread_count/" /mnt/etc/pacman.conf
  sed -i "s/#CheckSpace/CheckSpace/g" /mnt/etc/pacman.conf
  sed -i "s/#DownloadUser = alpm/DownloadUser = alpm/g" /mnt/etc/pacman.conf
  sed -i "s/#VerbosePkgLists/VerbosePkgLists/g" /mnt/etc/pacman.conf
  sed -i "s/#Color/Color/g" /mnt/etc/pacman.conf
  sed -i "/Color/a ILoveCandy" /mnt/etc/pacman.conf
}

# User Input Required
# requires arch-chroot into arch install first
setup_package_configs() {
  # pacstrapping necessary packages to install
  echo "Package installation and config setup"

  read -p "Do you want to enable AUR packages? (Y/n): " -r answer
  if [ "$answer" != "N" ] && [ "$answer" != "n" ]; then
    sed -i 's/^#\[multilib\]/[multilib]/; s|^#Include = /etc/pacman\.conf|Include = /etc/pacman.conf|' /mnt/etc/pacman.conf

    # my chosen AUR helper is Paru, but can be changed post install
    cd /tmp || exit
    git clone https://aur.archlinux.org/paru.git
    cd paru || exit
    makepkg -si
    cd - || exit
  fi
}

generate_fstab() {
  genfstab -U /mnt > /mnt/etc/fstab
}

setup_root() {
  pacstrap /mnt base base-devel linux linux-firmware git lvm2 vim nvim nano cryptsetup networkmanager zsh efibootmgr
}

# User Input Required
# requires arch-chroot into arch install first
setup_hostname() {
  while true; do
    read -p "Enter a system hostname: " -r hostname

    read -p "Are you happy with the hostname $hostname? (y/N) " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      echo "$hostname" > /mnt/etc/hostname
      break
    fi
  done
}

# User Input Required
# requires arch-chroot into arch install first
setup_user_details() {
  # setup root and local username / hostname and password
  # also grant user root permissions
  # will set shell to Zsh by default, although that can be changed post install

  echo "Setting Sudoers details"
  echo "Be very careful when modifying this file" 
  echo "Look for the line that contains '%wheel ALL=(ALL:ALL) ALL' and remove the '#' at the front."
  read -p "Use Vim or Nano to edit this file? (1: Nano (default) | 2: Vim)" -r answer
  if [ "$answer" = "2" ]; then
    arch-chroot /mnt visudo
  else
    EDITOR=nano arch-chroot /mnt visudo
  fi

  echo "Setting root user password"
  arch-chroot /mnt passwd

  while true; do
    echo "Setting username and password"

    read -p "Enter a username: " -r username

    read -p "Are you happy with the username $username? (y/N) " -r answer
    if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
      arch-chroot /mnt useradd -m -G wheel -s /usr/bin/zsh "$username"

      read -p "Do you want to set a password? (y/N) " -r answer
      if [ "$answer" = "y" ] || [ "$answer" = "Y" ]; then
        arch-chroot /mnt passwd "$username"
      else
        echo "No password set for user: $username"
      fi

      break
    fi
  done
}

# User Input Required
# requires arch-chroot into arch install first
setup_internet() {
  # Not needed for devices connected to Ethernet
  nmtui
}

# wip
setup_bootloader() {
  echo test
}

# Entrypoint
main
