#!/bin/bash

sudo pacman -S --needed - < packages.txt

cp -r ../Arch-Dotfiles/* $HOME/.config/*
