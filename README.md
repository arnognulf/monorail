🚝 Monorail Prompt
==================

Monorail is a simple and beautiful shell prompt for Bash, Zsh, Fish, and Posix shells with customizable gradient colors.

![Animation showing changing gradient in monorail_gradient by selecting them in fzf with preview. Aftwards, two colors are entered manually to create a gradient](images/animation_dark.gif#gh-dark-mode-only)
![Animation showing changing gradient in monorail_gradient by selecting them in fzf with preview. Aftwards, two colors are entered manually to create a gradient](images/animation_light.gif#gh-light-mode-only)

Features
--------
* Fast start-up and rendering of prompt.
* Horizontal gradient "monorail" line across the terminal.
* Theme selector of pre-computed gradients and images.
* Gradient creator command with similar syntax to css gradients.
* Favicon like title icons for commands and folders

Installation
============
Common
------
The following dependencies are recommended but not required:
`bc`, `xxd`, `fzf`, and `ImageMagick`

On Debian and Ubuntu based systems, these can be installed with

`sudo apt install bc xxd fzf imagemagick`

Download monorail as follows:

```sh
mkdir -p ~/.local/share
cd ~/.local/share
git clone https://github.com/arnognulf/monorail
```
(if not using git, download zip from https://github.com/arnognulf/monorail/archive/refs/heads/master.zip , unzip and place contents of monorail-master in ~/.local/share/monorail)

Bash
----
For bash, add the following line to ~/.bashrc

```bash
. ~/.local/share/monorail/monorail.bash
```
Open a new terminal for changes to take effect.

Zsh
----
For zsh, add the following line to ~/.zshrc

```sh
. ~/.local/share/monorail/monorail.zsh
```
Open a new terminal for changes to take effect.

Fish
----
Create the ~/.config/fish/conf.d directory:
```fish
mkdir -p ~/.config/fish/conf.d/
```
Add the following to ~/.config/fish/conf.d/load_monorail.fish
```fish
source ~/.local/share/monorail/monorail.fish
```
Open a new terminal for changes to take effect.

Brush
----
For brush, remove previous additions to ~/.bashrc and add the following lines to ~/.bashrc

```sh
if [[ -n $BRUSH_VERSION ]];then
. ~/.local/share/monorail/monorail.sh
else
. ~/.local/share/monorail/monorail.bash
fi
```
Open a new terminal for changes to take effect.


Posix sh and Ksh
----------------
Add the following to ~/.profile
```sh
ENV="$HOME"/.shrc
export ENV
```
Add the following to ~/.shrc
```sh
. ~/.local/share/monorail/monorail.sh
```

Log out and log in for changes to take effect.

Yash
----
Add the following to ~/.yashrc
```sh
. ~/.local/share/monorail/monorail.sh
```
Open a new terminal for changes to take effect.

Usage
=====
Change gradient
---------------
`monorail_gradient` without arguments brings up an fzf selection of pre-computed gradients.

Run `monorail_gradient` to compute a custom prompt gradient:
```
monorail_gradient b1e874 1  00d4ff 100
```
The `gradient` command has a simple syntax which gives an easy translation of gradients from https://cssgradient.io/ and https://uigradients.com.

Arguments come in pairs, multiple pairs may be specified.
Each pair has a percentage (1-100) and a color value in hex, eg:

```sh
monorail_gradient b1e874 1  c324f5 30  00d4ff 100
```

There is also a CSS like rgb helper to translate rgb colors to hex:

```sh
monorail_gradient  $(rgb 231,67,42) 1  $(rgb 29,67,85) 42  $(rgb 16,57,163) 100
```


Run `monorail_textgradient` to change prompt gradient text:
```sh
monorail_textgradient  ffffff 1  444444 100
```


Set image as gradient
---------------------
Use `monorail_image` with an image as argument to set the image as gradient.

`monorail_image` without arguments brings up an fzf selection of images to use as prompt "background".

Changing colors
---------------
Run `monorail_color` to change foreground
```sh
monorail_color fffaf1
```

Run `monorail_color` with a second color parameter to change background as well
```sh
monorail_color 00cc44 000000
```

To specify RGB colors, use the rgb() function as follows:
```sh
monorail_color  $(rgb 231,67,42) $(rgb 16,00,163) 
```

`monorail_color` without arguments brings up an fzf selection of colors.

Disabling colors
================
On terminals where you want to use the built-in color setting functionality, the monorail color scheme can be disabled with:

```sh
monorail_color None
```

Note: the terminal needs to be restarted since monorail cannot restore the original color.

On slow network links (ssh, mosh), prompt rendering speed can be increased by disabling gradients:
```sh
monorail_gradient None
```

Favicon titles
==============
![Multiple tabs where each tab has their own emoji icon](images/favicons.png)

Use an emoji in the title as a favicon so the context of the terminal tab can be easily visualized even if the full text is not shown.


Different folders have their own icons, being in a git folder shows the construction icon for instance.


Favicons are not enabled for monorail compat (ksh) since emoji fonts and clor rendering on emojis are not very common on simpler window managers.

Timing statistics
=================

By default, commands are measured and will emit a popup notification and audible beep as well as terminal bell if they take longer than 30 seconds.


This is useful for starting a long-running task, and then reading up on another subject, or drinking a coffee until the computer notifies that the task is complete.



![Long running command finished with statistics, and popup visible](images/timing.png)

Defining icons, statistics, and priorities
------------------------------------------

To configure app icons, and wether to emit a notification or not, we need to define what category of category a command is:

* interactive command - reponsive to user input, no notification when ended.
* batch command - user input is either not possible or not frequent, can be long-running and thus a notification is needed when ending.

Interactive commands
--------------------
Interactive commands are commands that should be responsive for user input or run with low latency.



These commands should run with high priority so they respond quickly to user requests or play sounds without interrupts.


Timing statistics will not be collected for interactive commands since the exit is not dependent on runtime but rather user initiated exit.


* no measurement of running time.
* no notification when exiting.
* high priority, important for a responsive system.
* examples: text editors, media players, and debuggers.


Declaring an interactive process:

```sh
_monorail_cmd_interactive 📝 vim
```

Batch commands
--------------
Batch commands are commands that consumes lots of CPU resources and are not sensitive to latency.



These commands should run with low priority so they don't interfere with interactive commands that needs low latency.


* measurement of time is important for statistics and troubleshooting.
* notification so user can focus on other task until batch process is complete.
* low priority, user interactivity is more important than a batch process.
* examples: compilation tools, encoding of video, and text search utilities such as grep and find.


Declaring a batch command:

```sh
_monorail_cmd_batch ⚒️  make
```

Predefined list of commands
---------------------------
Default commands and icons are read from `~/.config/monorail/commands-$(hostname -s).conf` .

Supported shells
================
Tested on
* [bash](https://www.gnu.org/software/bash/) 5.2
* [zsh](https://www.zsh.org/) 5.9
* [fish](https://fishshell.com/) 4.2.1 
* [yash](https://magicant.github.io/yash/) 2.60
* [busybox ash](https://busybox.net/)
* [busybox hush](https://busybox.net/)
* [Oils osh](https://oils.pub/) Oils osh 0.37.0
* [Debian dash](https://manpages.debian.org/main/dash/dash.1.en.html) 0.5.12
* [MirBSD ksh](https://github.com/MirBSD/mksh) `@(#)MIRBSD KSH R59 2025/12/23 +Debian`
* [NetBSD ksh](https://man.netbsd.org/ksh.1)
* [OpenBSD ksh](https://man.openbsd.org/ksh)
* [brush](https://github.com/reubeno/brush) - works with posix sh fallback as of `brush 0.4.0 (cargo:0.4.0)`.
* [ksh93](https://github.com/ksh93/ksh) u+m 1.1.0 - works correctly after 2026-12: ecae064fca878b87fef52d038b4a7d9463eb96e6
* [NetBSD 11 sh](https://man.netbsd.org/sh.1) - gradients disabled due to shell bugs
* [FreeBSD 15 sh](https://man.freebsd.org/cgi/man.cgi?sh(1)) - gradients disabled due to shell bugs
* [Guile As Shell](https://codeberg.org/guix/gash/) - does not work yet. 

Terminal features
=================
Truecolor gradients
-------------------
Monorail gradients are drawn with the truecolor escape codes which are supported on most modern terminals.


See https://github.com/termstandard/colors for a comprehensive list of supported terminals.


Notably, macOS Terminal prior to macOS 26 Tahoe does not support truecolor.

Color setting with `monorail_color`
------------------------------------
Foreground, background, and 16 color theming are set with `monorail_color`.

For an extensive list of supported terminals, see:

https://vtdn.dev/docs/osc/osc10
https://vtdn.dev/docs/osc/osc11
https://vtdn.dev/docs/osc/osc12

Automatically detect columns and lines on serial terminals
----------------------------------------------------------
Monorail automatically detects size on serial terminals and sets COLUMNS and LINES so your editor works even in a non-80x24 window.

Customization variables
=======================

`MONORAIL_DIR` set installation dir
-----------------------------------
MONORAIL_DIR can be set to a custom directory.

Examples (sh):

`MONORAIL_DIR=${XDG_DATA_HOME}/monorail`

or as a submodule to dotfiles:

`MONORAIL_DIR=${MY_DOTFILESDIR}/monorail`

`MONORAIL_CONFIG` set configuration dir
---------------------------------------
Examples (sh):

`MONORAIL_CONFIG=${XDG_CONFIG_HOME}/monorail`

`MONORAIL_TIMEOUT=n` configure duration until command notification/statistics is shown
--------------------------------------------------------------------------------------
After 30s monorail displays a longrunning command notification.

The timeout can be configured to a custom value of _n_ seconds.


`MONORAIL_COMPAT=1` force use of compat mode
--------------------------------------------
Override monorails terminal detection and go to posix sh compat mode.
Please report when this is needed.

`MONORAIL_DISABLE_COMPAT=1` disable compat
------------------------------------------
Override monorails terminal detection and use bash/zsh mode - overrides MONORAIL_COMPAT.
Please report when this is needed.

FAQ
===
Q: Why is prompt icon not working in ghostty?

A: Ghostty overrides the title set by monorail.
Add the following to ~/.config/ghostty/config:
```
shell-integration-features = no-title, no-cursor
```
Q: Why is prompt icon not working in Konsole?

A: Konsole overrides the title set by monorail.

Go to Settings -> General -> [X] Show window title on the titlebar.

Contributions
=============
Contributing themes
-------------------
Avoid trademarks and names of organizations (political and apolitical).


I do not wish to infringe trademarks, nor do I want to endorse organizations that may turn supervillan the next day.


Also, please keep gradients look-up-tables at up to 200 elements to conserve space.

License
-------
Monorail is availible under the MIT license.

Colorthemes in colors/ are available under various OSS licenses. See each colorscheme for details.

Credits
-------
Oklab: A perceptual color space for image processing: https://bottosson.github.io/posts/oklab/


How to calculate color contrast: https://www.leserlich.info/werkzeuge/kontrastrechner/index-en.php


`bc(1)` helper functions: http://phodd.net/gnu-bc/code/logic.bc


bash-preexec which enables timing statistics: https://github.com/rcaloras/bash-preexec


StackExchange discussion on how to differentiate if user pressed ENTER or entered a command: https://unix.stackexchange.com/questions/226909/tell-if-last-command-was-empty-in-prompt-command


ghosh uiGradients for the large collection of beautiful uiGradients that many monorail themes are based upon: https://github.com/ghosh/uiGradients

iTerm2 color schemes: https://github.com/mbadolato/iTerm2-Color-Schemes

licensing discussion in iTerm2 color themes which are used to filter out OSS themes: https://github.com/mbadolato/iTerm2-Color-Schemes/issues/638

