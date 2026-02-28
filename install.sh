#!/bin/bash

sudo pacman -S --needed - < packages.txt

cp -r ../Arch-Dotfiles/* $HOME/.config/*

flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo

flatpak install com.discordapp.Discord
flatpak install com.github.tchx84.Flatseal
flatpak install com.saivert.pwvucontrol
flatpak install com.vysp3r.ProtonPlus
