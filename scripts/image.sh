#!/bin/sh
# Copyright (c) 2025 Thomas Eriksson
# SPDX-License-Identifier: BSD-3-Clause
TEMPDIR=$(mktemp -d)
# shellcheck disable=SC2154 # _mr_hostname is lowercase but seems to be required to be uppercase for shellcheck to treat it as global env
cp "${MONORAIL_CONFIG}/colors-${_mr_hostname}.conf" "${TEMPDIR}"/current.conf
touch "${TEMPDIR}"/current.conf
# shellcheck source=scripts/callbacks.inc.sh
. "${MONORAIL_DIR}"/scripts/callbacks.inc.sh
# shellcheck source=scripts/sandbox.inc.sh
. "${MONORAIL_DIR}"/scripts/sandbox.inc.sh

_MAIN() {
	if [ "$ZSH_NAME" ]; then
		setopt KSH_ARRAYS
		setopt prompt_subst
	fi
	case "$1" in
	-h | --help)
		echo "
Set monorail gradient to the center line of an image.
Without arguments an fzf menu of images will be displayed.

Usage:
    monorail_image <IMAGE>
 
Examples:
    monorail_image /usr/share/backrounds/wallpaper.jpg
"
		exit 1
		;;
	esac

	if command -v identify >/dev/null 2>/dev/null && command -v convert >/dev/null 2>/dev/null; then
		:
	else
		echo "error: please install imagemagick"
		exit 42
	fi

	if [ -z "$DEST" ]; then
		DEST="${MONORAIL_CONFIG}/colors-${_mr_hostname}.conf"
	fi

	if [ -z "$1" ]; then
		for REQUIRED_SHELL in bash zsh ksh; do
			PREVIEW_SHELL=$(command -v "${REQUIRED_SHELL}")
			if [ "$PREVIEW_SHELL" ]; then
				break
			fi
		done
		if [ -z "$PREVIEW_SHELL" ]; then
			echo "error: preview requires bash, zsh, or ksh to be installed"
			exit 42
		fi

		if command -v fzf >/dev/null 2>/dev/null; then
			:
		else
			echo "error: please install fzf"
			exit 42
		fi
		if [ -z "$_MONORAIL_IMAGE_DIR" ]; then
			_MONORAIL_IMAGE_DIR=$XDG_PICTURES_DIR
		fi

		THEME=$(cd "${_MONORAIL_IMAGE_DIR}" && fzf --preview "$PREVIEW_SHELL ${MONORAIL_DIR}/scripts/preview.sh {}")

		if [ -n "$THEME" ]; then
			THEME="${_MONORAIL_IMAGE_DIR}/$THEME"
		else
			exit 1
		fi
	else
		THEME="$1"
	fi
	if ! cat "$THEME" | _SANDBOX identify - >/dev/null 2>/dev/null; then
		echo "monorail_image: decoding failed"
		exit 1
	fi

	if [ -e "$THEME" ]; then
		:
	else
		echo "monorail_image: $THEME not found"
		exit 1
	fi

	rm "${DEST}"
	# identify will report size
	WIDTH=$(cat "${THEME}" | _SANDBOX identify - | awk '{ print $3 }' | cut -dx -f1 | head -n1)
	HEIGHT=$(cat "${THEME}" | _SANDBOX identify - | awk '{ print $3 }' | cut -dx -f2 | head -n1)

	ADD_WHITE_PROMPT_TEXT_LUT
	{
		printf "_monorail_gradient"

		for RGB in $(_SANDBOX convert -crop "$WIDTH"x1+0+$((HEIGHT / 2)) -scale 200x "${THEME}" RGB:- | xxd -ps -c3); do
			echo " \\"
			printf "\"%s;%s;%s\"" $((0x$(echo "$RGB" | cut -c1-2))) $((0x$(echo "$RGB" | cut -c3-4))) $((0x$(echo "$RGB" | cut -c5-6)))
			I=$((I + 1))
		done
		echo ""
		echo ""
	} >>"${DEST}"

	ADD_CURRENT_COLORS
	"${MONORAIL_DIR}"/scripts/send_winch.sh
}
_MAIN "$@"
