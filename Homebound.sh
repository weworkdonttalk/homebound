#!/bin/sh
printf '\033c\033]0;%s\a' Homebound
base_path="$(dirname "$(realpath "$0")")"
"$base_path/Homebound.x86_64" "$@"
