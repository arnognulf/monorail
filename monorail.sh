#!/bin/sh
# Copyright (c) 2025 Thomas Eriksson
# SPDX-License-Identifier: BSD-3-Clause
# monorail.sh is the fallback of monorail.bash/zsh if using a non-supported terminal or a non-supported shell.
# binary characters cannot be directly declared in posix sh, so we need to use printf to create them
# forking a subshell is expensive, so these values must be cached
_MONORAIL_CR=$(printf '\015')
_MONORAIL_ESC=$(printf '\033')
_MONORAIL_BEL=$(printf '\007')
# use the 'Unit Separator' as a dummy intermediate 1 byte character that
# later will be translated to a 3 byte UTF-8 elipsis
_MONORAIL_US=$(printf '\037')
unset _MONORAIL_UPDATING

[ -z "$MONORAIL_DIR" ] && MONORAIL_DIR="$HOME/.local/share/monorail"
[ -z "$MONORAIL_CONFIG" ] && MONORAIL_CONFIG="$HOME/.config/monorail"

# some terminals cannot display UTF-8 despite locale being set
case $TERM in
linux | vt* | Eterm | wsvt*)
	:
	;;
xterm-256color | foot | alacritty)
	_MONORAIL_LANG=en_US.UTF-8
	;;
*)
	# netbsd sets LC_CTYPE, Linux sets LANG
	if [ "$XTERM_LOCALE" ]; then
		_MONORAIL_LANG=$XTERM_LOCALE
	elif [ "$LANG" ]; then
		_MONORAIL_LANG=$LANG
	else
		_MONORAIL_LANG=$LC_CTYPE
	fi
	;;
esac
_MONORAIL_NORMAL="|"
_MONORAIL_LINE_SEGMENT=_
_MONORAIL_ELIPSIS="..."
_MONORAIL_OFFSET=0

I=0
for SIZE in $(stty size); do
	if [ "$I" = 0 ]; then
		LINES=$SIZE
	else
		COLUMNS=$SIZE
	fi
	I=$((I + 1))
done
# if `stty size` do not report valid size, default to 80x24
if [ -z "$COLUMNS" ] || [ "$COLUMNS" = 0 ]; then
	COLUMNS=80
	LINES=24
fi
export COLUMNS
export LINES

# freebsd 15 sh(1) and netbsd 11 sh(1) cause segfaults, hangs, or garbled output
# use the ascii-only dumb prompt for these
if [ "$(uname -s)" = NetBSD ] && [ "$0" = "-sh" ]; then
	_MONORAIL_DUMB_TERMINAL=1
	_MONORAIL_NORMAL="|"
	_MONORAIL_OFFSET=1
	_MONORAIL_LANG=""
	_MONORAIL_LINE_SEGMENT=_
	_MONORAIL_ELIPSIS=...
elif [ "$(command -v freebsd_wordexp 2>/dev/null)" = "freebsd_wordexp" ] ||
	[ "$(uname -s)" = NetBSD ] && [ "$0" = sh ]; then
	_MONORAIL_DUMB_TERMINAL=1
	_MONORAIL_NORMAL="|"
	_MONORAIL_OFFSET=1
	_MONORAIL_LANG=""
	_MONORAIL_LINE_SEGMENT=_
	_MONORAIL_ELIPSIS=...
elif [ "$MC_TMPDIR" ]; then
	_MONORAIL_DUMB_TERMINAL=1
	_MONORAIL_NORMAL="|"
else
	case $TERM in
	wsvt* | linux)
		# disable underline for terminals that does not handle them well
		_MONORAIL_NO_UL_TERMINAL=1
		_MONORAIL_ANSI_TERMINAL=1
		;;
	"ansi") _MONORAIL_ANSI_TERMINAL=1 ;;
	"vt"???)
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_ANSI_TERMINAL=1
		# terminal size detection needs further work on zsh and ksh
		if [ "$BASH_VERSION" ] || [ -z "$ZSH_NAME" ] && [ -z "$KSH_VERSION" ]; then
			# on Linux serial port, the size as reported from ioctl is always 80x24. Don't ask for it again as we're autodetecting it at monorail startup
			# shellcheck disable=SC3044 # statement only runs in bash
			[ "$BASH_VERSION" ] && shopt -u checkwinsize

			# ask terminal for its size
			# on serial terminals there is normally no COLUMNS/LINES set
			# https://gist.github.com/asmagill/4b792359c7a01da46b2d
			# https://unix.stackexchange.com/questions/464930/can-i-read-a-single-character-from-stdin-in-posix-shell
			_MONORAIL_TTY_SETTINGS=$(stty -g)
			COLUMNS=-1
			LINES=0
			CHAR=""

			if [ -z "$BASH_VERSION" ] && [ -z "$ZSH_NAME" ] && [ -z "$KSH_VERSION" ]; then
				stty -icanon
			fi
			printf '\n\e[8m\e7\e[999;999H\e[6n' >/dev/tty
			while [ "$CHAR" != 'R' ]; do
				if [ "$BASH_VERSION" ]; then
					# shellcheck disable=SC3045 # will only be interpreted in bash
					read -r -n1 CHAR
				else
					CHAR=$(dd ibs=1 count=1 2>/dev/null)
				fi
				case "$CHAR" in
				';')
					COLUMNS=0
					;;
				*)
					if [ "$CHAR" -ge 0 ] 2>/dev/null; then
						if [ $COLUMNS -ge 0 ]; then
							COLUMNS=$((COLUMNS * 10 + CHAR))
						else
							LINES=$((LINES * 10 + CHAR))
						fi
					fi
					;;
				esac
			done

			printf '\e[999;0H\e[K\e8\e[A\e[0m' >/dev/tty
			stty "$_MONORAIL_TTY_SETTINGS"
			stty cols $COLUMNS rows $LINES
		fi
		case $TERM in
		vt1??)
			# VT100 emulators normally do not support DEC alternate graphics
			# which is used to draw the horizontal line but sets "vt100"
			# as TERM for compatibility.
			# Detect these terminals by checking if they have supported sizes.
			# For instance, VGA text console (Linux/NetBSD/FreeBSD) is normally 80x25.
			if [ "$COLUMNS" = 80 ] || [ "$COLUMNS" = 132 ]; then
				if [ "$LINES" = 24 ] || [ "$LINES" = 14 ]; then
					_MONORAIL_VT1XX_TERMINAL=1
					_MONORAIL_LINE_SEGMENT=s
					_MONORAIL_OFFSET=$((COLUMNS / 2))
				fi
			fi
			# xterm can properly emulate vt100
			if [ "$XTERM_LOCALE" ]; then
				_MONORAIL_VT1XX_TERMINAL=1
				_MONORAIL_OFFSET=$((COLUMNS / 2))
				_MONORAIL_LINE_SEGMENT=s
			else
				# on terminals claiming to be vt100, but not capable, disable underline
				_MONORAIL_NO_UL_TERMINAL=1
			fi
			;;
		*)
			# On vt220, we can use underline which is widely supported.
			# For instance, systemd (Linux) sets serial terminals to "vt220" for compatibility.
			_MONORAIL_LINE_SEGMENT=" "
			;;

		esac
		;;
	"wyse60" | "wy60" | "wy50" | "wy160")
		_MONORAIL_OFFSET=1
		# TODO: fix after the cursor positioning revamp
		#_MONORAIL_REVERSE="$_MONORAIL_PREHIDE${_MONORAIL_ESC}G4$_MONORAIL_POSTHIDE"
		#_MONORAIL_NORMAL="$_MONORAIL_PREHIDE${_MONORAIL_ESC}G0$_MONORAIL_POSTHIDE"
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_DUMB_TERMINAL=1
		;;
	"dm2500" | "dumb" | "vt50")
		# uppercase only terminals have no underscore character
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_DUMB_TERMINAL=1
		_MONORAIL_LINE_SEGMENT=-
		_MONORAIL_NORMAL="!"
		_MONORAIL_OFFSET=1
		;;
	"tek"*)
		# dumb lowercase terminals
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_DUMB_TERMINAL=1
		_MONORAIL_OFFSET=2
		if [ "$TERM" = "tek4010" ]; then
			_MONORAIL_LINE_SEGMENT=-
			_MONORAIL_NORMAL="!"
		else
			_MONORAIL_NORMAL="|"
		fi
		;;
	vt?? | "ibm-327"* | "dp33"?? | "adm3a" | "hp2621" | "hz1500" | "wy30" | "vc404" | "dg2"*)
		# dumb lowercase terminals
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_OFFSET=1
		_MONORAIL_DUMB_TERMINAL=1
		_MONORAIL_NORMAL="|"
		;;
	"tty"* | "tn"* | "ti"*)
		_MONORAIL_DUMB_TERMINAL=1
		_MONORAIL_NORMAL="|"

		;;
	"xterm-color" | "xterm-16color")
		_MONORAIL_ANSI_TERMINAL=1
		_MONORAIL_XTERM_TERMINAL=1
		;;
	"at386" | "hft" | "scoansi")
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_ANSI_TERMINAL=1
		_MONORAIL_OFFSET=1
		;;
	"aaa" | "sun" | "wy370")
		[ "$BASH_VERSION" ] && bind 'set enable-bracketed-paste off'
		_MONORAIL_ANSI_TERMINAL=1
		;;
	Eterm | screen.*)
		_MONORAIL_NO_UL_TERMINAL=1
		_MONORAIL_ANSI_TERMINAL=1
		_MONORAIL_XTERM_TERMINAL=1
		;;
	*)
		_MONORAIL_ANSI_TERMINAL=1
		_MONORAIL_XTERM_TERMINAL=1
		# shellcheck disable=SC2027,SC2086 # shellcheck confused on globbing
		if [ -n "$XTERM_VERSION" ] && [ "$(echo \"$XTERM_VERSION\" | cut -d'(' -f2 | cut -d')' -f1)" -gt 330 ]; then
			_MONORAIL_TRUECOLOR_TERMINAL=1
		fi
		# screen and linux vt accepts truecolor control sequencies, but do not display truecolor satisfactory
		if [ "$TERM_PROGRAM" = "GNUstep_Terminal" ]; then
			_MONORAIL_XTERM_TERMINAL=1
		fi
		case $COLORTERM in
		"" | "truecolor" | "24bit" | "rxvt-xpm")
			if [ "$TERM" != "linux" ]; then
				_MONORAIL_TRUECOLOR_TERMINAL=1
			fi
			;;
		esac
		case "$_MONORAIL_LANG" in
		*.UTF-8)
			# UTF-8 "Lower one eighth block"
			_MONORAIL_LINE_SEGMENT=$(printf '\342\226\201')
			_MONORAIL_ELIPSIS=$(printf '\xe2\x80\xa6')
			:
			;;
		esac
		;;
	esac
fi

_mr_hostname=$(hostname | cut -d. -f1 | awk '{print tolower($0)}')
# colors-*.conf must exist but may be empty if no color settings are wanted
if [ ! -e "$MONORAIL_CONFIG"/colors-"$_mr_hostname".conf ]; then
	mkdir -p "$MONORAIL_CONFIG"
	cat "$MONORAIL_DIR"/gradients/Default.conf "$MONORAIL_DIR"/colors/Default.conf >"$MONORAIL_CONFIG"/colors-"$_mr_hostname".conf 2>/dev/null
fi
if [ "$_MONORAIL_XTERM_TERMINAL" ] || [ "$_MONORAIL_ANSI_TERMINAL" ]; then
	# vscode does not support disabling line wrap
	if [ "$TERM_PROGRAM" != "vscode" ]; then
		_MONORAIL_DISABLE_WRAP="${_MONORAIL_ESC}[?7l"
	fi
	_MONORAIL_REVERSE="${_MONORAIL_ESC}[7m"
	_MONORAIL_NORMAL="${_MONORAIL_ESC}[?25h${_MONORAIL_ESC}[?7h${_MONORAIL_ESC}[0m"
fi
if [ "$ZSH_NAME" ]; then
	setopt prompt_subst
fi
_monorail_fallback() {
	_MONORAIL_LINE="$_MONORAIL_CR"
	if [ "$_MONORAIL_VT1XX_TERMINAL" ]; then
		_MONORAIL_LINE="${_MONORAIL_LINE}${_MONORAIL_ESC}[0m"
	fi
	while [ "$I" -lt "$LINE_WIDTH" ]; do
		_MONORAIL_LINE="$_MONORAIL_LINE$_MONORAIL_LINE_SEGMENT"
		I=$((I + 1))
	done
	# shellcheck disable=SC1078,SC1079 # deliberate newline needed for line calculation
	CURSOR_POSITION_FIXUP="${_MONORAIL_ESC}[A
${_MONORAIL_ESC}["$(printf "%0$((_MONORAIL_TEXT_LEN - 3))d" "$_MONORAIL_TEXT_LEN")C

	if [ "$_MONORAIL_VT1XX_TERMINAL" ]; then
		_MONORAIL_LINE="$_MONORAIL_ESC(0${_MONORAIL_ESC}#5$_MONORAIL_LINE${_MONORAIL_ESC}(B${_MONORAIL_ESC}#6
$_MONORAIL_REVERSE$_MONORAIL_TEXT$_MONORAIL_NORMAL "
	elif [ "$_MONORAIL_ANSI_TERMINAL" ]; then
		if [ "$_MONORAIL_NO_UL_TERMINAL" ]; then
			_MONORAIL_LINE="$_MONORAIL_LINE${_MONORAIL_ESC}[0m$_MONORAIL_REVERSE$_MONORAIL_TEXT$_MONORAIL_NORMAL "
		else
			_MONORAIL_LINE="${_MONORAIL_ESC}[4m$_MONORAIL_LINE${_MONORAIL_ESC}[0m$_MONORAIL_REVERSE$_MONORAIL_TEXT$_MONORAIL_NORMAL "
		fi
	else
		_MONORAIL_LINE="$_MONORAIL_LINE
$_MONORAIL_TEXT"
	fi
}
if [ "$_MONORAIL_TRUECOLOR_TERMINAL" ]; then
	# shellcheck disable=SC2120 # callback function, arguments passed in separate file
	_monorail_colors() {
		# 0-15   `0`-`f` (hex) = ansi color
		# 16     `g`           = foreground
		# 17     `h`           = background
		# 18     `i`           = bold color
		# 19     `j`           = selection color
		# 20     `k`           = selected text color
		# 2     `l`           = cursor
		# 22     `m`           = cursor text (not present in any iTerm2-Color-Schemes)
		_MONORAIL_COLORS=""
		I=0
		while [ "$1" ]; do
			if [ $I -lt 16 ]; then
				_MONORAIL_COLORS="$_MONORAIL_COLORS$_MONORAIL_ESC]4;$I;#$1$_MONORAIL_BEL"
			elif [ $I = 16 ]; then
				_MONORAIL_COLORS="$_MONORAIL_COLORS$_MONORAIL_ESC]10;#$1$_MONORAIL_BEL"
			elif [ $I = 17 ]; then
				_MONORAIL_COLORS="$_MONORAIL_COLORS$_MONORAIL_ESC]11;#$1$_MONORAIL_BEL"
			elif [ $I = 18 ]; then
				_MONORAIL_CURSOR_COLOR=$1
			fi
			shift
			I=$((I + 1))
		done
	}
	# shellcheck disable=SC2120 # callback function, arguments passed in separate file
	_monorail_textgradient() {
		_PROMPT_TEXT_LUT=$1
	}
	# shellcheck disable=SC2120 # callback function, arguments passed in separate file
	_monorail_gradient() {
		LUT_SIZE=0
		for _ in "$@"; do
			LUT_SIZE=$((LUT_SIZE + 1))
		done
		if [ -z "$_PROMPT_TEXT_LUT" ]; then
			_PROMPT_TEXT_LUT="255;255;255"
		fi
		_MONORAIL_TEXT_LINE=""
		_MONORAIL_LINE=""
		POS=0
		OLDPOS=0
		I=0
		while [ "$I" -lt "$LINE_WIDTH" ]; do
			POS=$((LUT_SIZE * I / $((COLUMNS + 1))))
			SHIFT=$((POS - OLDPOS))
			if [ $SHIFT -gt 0 ]; then
				shift $SHIFT
			fi
			if [ "$I" = "$_MONORAIL_TEXT_LEN" ]; then
				RGB_CUR_COLOR="$1"
			fi
			OLDPOS=$POS
			_MONORAIL_LINE="$_MONORAIL_LINE${_MONORAIL_ESC}[38;2;${1}m$_MONORAIL_LINE_SEGMENT"
			# ksh93 tries to parse the control sequences itself,
			# unfortunately, ksh93u+m 1.0.10 does not parse all
			# control sequences correctly, this means that when the
			# prompt string is 1/3 of the screen and the text wraps
			# around: it cannot be unwrapped to previous line with
			# backspace.
			# upgrade to ksh93u+m 1.1.0 or later to resolve this
			if [ "$I" -lt "$((_MONORAIL_TEXT_LEN - 1))" ]; then
				_MONORAIL_TEXT_LINE="$_MONORAIL_TEXT_LINE${_MONORAIL_ESC}[48;2;${1}m"$(printf "%s" "$_MONORAIL_TEXT" | cut -c$((I + 1)))
			fi
			I=$((I + 1))
		done
		case "$_MONORAIL_LANG" in
		*.UTF-8)
			_MONORAIL_TEXT_LINE=$(printf "%s" "$_MONORAIL_TEXT_LINE" | LC_ALL=C sed "s/$_MONORAIL_US/$_MONORAIL_ELIPSIS/g")
			;;
		esac
		_MONORAIL_LINE="$_MONORAIL_LINE${_MONORAIL_ESC}[38;2;${_PROMPT_TEXT_LUT}m
${_MONORAIL_TEXT_LINE_INIT}$_MONORAIL_TEXT_LINE"

		RGB_CUR_R=$(echo "${RGB_CUR_COLOR}" | cut -d';' -f1)
		RGB_CUR_G=$(echo "${RGB_CUR_COLOR}" | cut -d';' -f2)
		RGB_CUR_B=$(echo "${RGB_CUR_COLOR}" | cut -d';' -f3)

		HEX_CURSOR_COLOR=$(printf "%.2x%.2x%.2x" "$RGB_CUR_R" "$RGB_CUR_G" "$RGB_CUR_B")
		_MONORAIL_CURSOR="${_MONORAIL_ESC}]12;#${HEX_CURSOR_COLOR}${_MONORAIL_BEL}"
	}
else
	_monorail_gradient() {
		:
	}
	_monorail_textgradient() {
		:
	}
	_monorail_colors() {
		:
	}
fi

_MONORAIL_UPDATE() {
	if [ "$_MONORAIL_UPDATING" ]; then
		return
	fi
	_MONORAIL_UPDATING=1

	# COLUMNS does not update on 'busybox sh'
	# get COLUMNS if unset
	I=0
	for SIZE in $(stty size); do
		if [ "$I" = 0 ]; then
			LINES=$SIZE
		else
			COLUMNS=$SIZE
		fi
		I=$((I + 1))
	done
	# if `stty size` do not report valid size, default to 80x24
	if [ -z "$COLUMNS" ] || [ "$COLUMNS" = 0 ]; then
		COLUMNS=80
		LINES=24
	fi
	export COLUMNS
	export LINES
	_MONORAIL_COLORS=""
	_MONORAIL_GIT_PS1=$(
		TERM=dumb GIT_CONFIG_GLOBAL="" LC_MESSAGES=C LC_ALL=C __git_ps1 ""
	)
	# some shells do not set PWD
	PWD=$(pwd)
	_MONORAIL_PWD_BASENAME=$(basename "$PWD")
	[ -z "$PWD_BASENAME" ] && PWD_BASENAME=/
	case $PWD in
	"$HOME") _MONORAIL_PWD_BASENAME="~" ;;
	esac
	if [ "$HOME" = "$PWD" ]; then
		TITLE=$_mr_hostname
	else
		TITLE=$_MONORAIL_PWD_BASENAME
	fi
	if [ "$_MONORAIL_XTERM_TERMINAL" ]; then
		_MONORAIL_TITLE="${_MONORAIL_ESC}]0;$TITLE$_MONORAIL_BEL$_MONORAIL_CR"
	fi

	_MONORAIL_TEXT=" $_MONORAIL_PWD_BASENAME$_MONORAIL_GIT_PS1 "
	I=0
	# cannot draw the end column in some terminals
	LINE_WIDTH=$((COLUMNS - _MONORAIL_OFFSET))
	_MONORAIL_LINE=

	# freebsd `wc` adds some cosmetic spacing that needs to be removed here
	# shellcheck disable=SC2000 # ${#variable} gives wrong results here
	_MONORAIL_TEXT_LEN=$(echo "${_MONORAIL_TEXT}" | wc -c | tr -d ' ')
	if [ "${_MONORAIL_TEXT_LEN}" -gt $((COLUMNS / 3)) ]; then

		# posix sh does not support the unicode elipsis char
		case "$_MONORAIL_LANG" in
		*.UTF-8)
			_MONORAIL_TEXT=" $_MONORAIL_US"$(echo "${_MONORAIL_TEXT}" | cut -c$((_MONORAIL_TEXT_LEN - $((COLUMNS / 3)) + 1))-"$_MONORAIL_TEXT_LEN")
			;;
		*)
			_MONORAIL_TEXT=" $_MONORAIL_ELIPSIS"$(echo "${_MONORAIL_TEXT}" | cut -c$((_MONORAIL_TEXT_LEN - $((COLUMNS / 3)) + 1))-"$_MONORAIL_TEXT_LEN")
			;;
		esac
		# shellcheck disable=SC2000 # ${#variable} gives wrong results here
		_MONORAIL_TEXT_LEN=$(echo "${_MONORAIL_TEXT}" | wc -c | tr -d ' ')
	fi

	# shellcheck source=scripts/dummy.conf
	. "$MONORAIL_CONFIG"/colors-"$_mr_hostname".conf >/dev/null 2>/dev/null ||
		. "$MONORAIL_CONFIG"/colors-"$_mr_hostname".conf
	if [ -z "$_MONORAIL_LINE" ] || [ "$_MONORAIL_VT1XX_TERMINAL" ]; then
		_monorail_fallback
	fi
	if [ "$_MONORAIL_XTERM_TERMINAL" ]; then
		_MONORAIL_LINE="$_MONORAIL_CR${_MONORAIL_ESC}[0m$_MONORAIL_LINE"
	elif [ "$_MONORAIL_VT1XX_TERMINAL" ]; then
		_MONORAIL_LINE="${_MONORAIL_ESC}[0m${_MONORAIL_ESC}(0$_MONORAIL_CR$_MONORAIL_LINE"
	fi

	if [ "$_MONORAIL_XTERM_TERMINAL" ]; then
		_MONORAIL_LINE="$_MONORAIL_LINE$_MONORAIL_ESC(1"
	elif [ "$_MONORAIL_VT1XX_TERMINAL" ]; then
		_MONORAIL_LINE="$_MONORAIL_LINE$_MONORAIL_ESC(B$_MONORAIL_REVERSE"
	fi
	# shellcheck disable=SC2153 # KSH_VERSION is spelled correctly
	case $KSH_VERSION in
	"Version "*93*)
		# ksh93u+m tries to parse control sequences itself, so skip the fixup code
		:
		;;
	*)
		if [ "$_MONORAIL_ANSI_TERMINAL" ]; then
			# shellcheck disable=SC1078,SC1079 # deliberate newline needed for line calculation
			CURSOR_POSITION_FIXUP="${_MONORAIL_ESC}[A
${_MONORAIL_ESC}["$(printf "%0$((_MONORAIL_TEXT_LEN - 3))d" "$_MONORAIL_TEXT_LEN")C
		else
			unset CURSOR_POSITION_FIXUP
		fi
		;;
	esac
	PS1="$_MONORAIL_CR$_MONORAIL_COLORS$_MONORAIL_TITLE$_MONORAIL_CURSOR$_MONORAIL_LINE$_MONORAIL_NORMAL $CURSOR_POSITION_FIXUP"
	unset _MONORAIL_LINE _MONORAIL_TEXT
	# shellcheck disable=SC2262 # cd needs to be aliased for ksh/bash/zsh
	if alias cd=_MONORAIL_CD >/dev/null 2>/dev/null; then
		# shellcheck disable=SC2329 # function is for interactive use
		_MONORAIL_CD() {
			unalias cd
			if [ "$1" ]; then
				# shellcheck disable=SC2164 # need to run _MONORAIL_UPDATE even if `cd` fails
				cd "$@"
				STATUS=$?
			else
				# shellcheck disable=SC2164 # need to run _MONORAIL_UPDATE even if `cd` fails
				cd "$HOME"
				STATUS=$?
			fi
			_MONORAIL_UPDATE
			return "$STATUS"
		}
	else
		# shellcheck disable=SC2329 # function is for interactive use
		cd() {
			# need to set/unset 'cd()' since not all shell have `builtin`
			unset -f cd 2>/dev/null
			if [ "$1" ]; then
				# shellcheck disable=SC2164 # need to run _MONORAIL_UPDATE even if `cd` fails
				cd "$@"
				STATUS=$?
			else
				# shellcheck disable=SC2164 # need to run _MONORAIL_UPDATE even if `cd` fails
				cd "$HOME"
				STATUS=$?
			fi
			_MONORAIL_UPDATE
			return "$STATUS"
		}
	fi
	unset _MONORAIL_UPDATING
}
unalias git 2>/dev/null
# shellcheck disable=SC2329 # function is for interactive use
git() {
	$(
		unset -f git >/dev/null 2>/dev/null
		unalias git >/dev/null 2>/dev/null
		command -v git
	) "$@"
	STATUS=$?
	_MONORAIL_UPDATE
	return $STATUS
}

# __git_ps1 posix sh compatible with version shipped in git
__git_ps1() {
	__GIT_PS1_REV="$($(
		unset -f git >/dev/null 2>/dev/null
		unalias git >/dev/null 2>/dev/null
		command -v git
	) symbolic-ref HEAD 2>/dev/null | cut -d/ -f3-1024 || $(
		unset -f git >/dev/null 2>/dev/null
		unalias git >/dev/null 2>/dev/null
		command -v git
	) describe HEAD 2>/dev/null)"
	if [ "$__GIT_PS1_REV" ]; then
		echo " ($__GIT_PS1_REV)"
	else
		__GIT_PS1_REV=$($(
			unset -f git >/dev/null 2>/dev/null
			unalias git >/dev/null 2>/dev/null
			command -v git
		) rev-parse HEAD 2>/dev/null | cut -c1-7)
		if [ "$__GIT_PS1_REV" ]; then
			echo " ((${__GIT_PS1_REV}...))"
		fi
	fi
	return 0
}

_ICON() {
	B="$1"
	shift
	FIRST_ARG="$1"
	(
		case "$FIRST_ARG" in
		_*)
			shift
			;;
		esac
		FIRST_ARG="$1"
		FIRST_NON_OPTION="$2"
		while true; do
			case "$FIRST_NON_OPTION" in
			'-' | '_' | '.')
				if [ "$FIRST_NON_OPTION" = '-u' ]; then
					shift 2
				else
					shift
				fi
				FIRST_NON_OPTION=$2
				;;
			*)
				break
				;;
			esac
		done
		[ -n "$B" ] && if [ -z "$FIRST_NON_OPTION" ]; then
			_TITLE "${FIRST_ARG##*/}"
		else
			_TITLE "${FIRST_NON_OPTION##*/}"
		fi
	) 1>&- 2>&-
	"$@"
}

# update monorail on window resizing
trap "_MONORAIL_UPDATE" WINCH
unalias monorail_color 2>/dev/null
monorail_color() {
	# shellcheck disable=SC2097,SC2098 # don't export variables only needed for monorail
	MONORAIL_CONFIG=$MONORAIL_CONFIG MONORAIL_DIR=$MONORAIL_DIR sh "$MONORAIL_DIR/scripts/color.sh"
}
unalias monorail_gradient 2>/dev/null
monorail_gradient() {
	# shellcheck disable=SC2097,SC2098 # don't export variables only needed for monorail
	_mr_hostname=$_mr_hostname MONORAIL_CONFIG=$MONORAIL_CONFIG MONORAIL_DIR=$MONORAIL_DIR sh "$MONORAIL_DIR/scripts/gradient.sh"
}
unalias monorail_image 2>/dev/null
monorail_image() {
	# shellcheck disable=SC2097,SC2098 # don't export variables only needed for monorail
	MONORAIL_CONFIG=$MONORAIL_CONFIG MONORAIL_DIR=$MONORAIL_DIR sh "$MONORAIL_DIR/scripts/image.sh"
}
unalias rgb 2>/dev/null
rgb() {
	"$0" "$MONORAIL_DIR/scripts/rgb.sh"
}
unalias monorail_rgb 2>/dev/null
monorail_rgb() {
	"$0" "$MONORAIL_DIR/scripts/rgb.sh"
}

if [ "$_MONORAIL_XTERM_TERMINAL" ]; then
	_TITLE() {
		# /dev/tty bypasses stdout/stdin so redirection is not disturbed
		printf "$_MONORAIL_ESC]0;%s$_MONORAIL_BEL" "$*" >/dev/tty 2>/dev/null
	}
else
	_TITLE() { :; }
fi
if [ "$ZSH_NAME" ]; then
	precmd() {
		_MONORAIL_UPDATE
	}
elif [ "$BASH_VERSION" ]; then
	# these are compat fixes for brush
	precmd() { :; }
	preexec() { :; }
	PROMPT_COMMAND="_MONORAIL_UPDATE"
else
	_MONORAIL_UPDATE
fi
