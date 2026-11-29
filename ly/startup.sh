#!/bin/sh
# Executed when starting Ly (before the TTY is taken control of)
# Applies a Tokyo Night 16-color palette on the Linux virtual console.

if [ "$TERM" = "linux" ]; then
	BLACK="13141C"
	DARK_RED="F7768E"
	DARK_GREEN="9ECE6A"
	DARK_YELLOW="E0AF68"
	DARK_BLUE="7AA2F7"
	DARK_MAGENTA="BB9AF7"
	DARK_CYAN="7DCFFF"
	LIGHT_GRAY="C0CAF5"
	DARK_GRAY="414868"
	RED="FF7A93"
	GREEN="B9F27C"
	YELLOW="FF9E64"
	BLUE="7DA6FF"
	MAGENTA="C099FF"
	CYAN="B4F9F8"
	WHITE="E6E8F0"

	COLORS="${BLACK} ${DARK_RED} ${DARK_GREEN} ${DARK_YELLOW} ${DARK_BLUE} ${DARK_MAGENTA} ${DARK_CYAN} ${LIGHT_GRAY} ${DARK_GRAY} ${RED} ${GREEN} ${YELLOW} ${BLUE} ${MAGENTA} ${CYAN} ${WHITE}"

	i=0
	while [ $i -lt 16 ]; do
		printf "\033]P%x%s" ${i} "$(echo "$COLORS" | cut -d ' ' -f$(( i + 1)))"
		i=$(( i + 1 ))
	done

	clear
fi
