
# config.bind('<Ctrl+/>', 'hint links spawn --detach mpv {hint-url}')
import setproctitle
# import dracula.draw
setproctitle.setproctitle("qutebrowser")

config.source('themes/qute-city-lights/city-lights-theme.py')

config.load_autoconfig(True)

# dracula.draw.blood(c, {
#     'spacing': {
#         'vertical': 6,
#         'horizontal': 8
#     }
# })

# Bindings
config.bind("gi", "hint inputs")
config.bind("<f12>", "inspector")

# config.unbind("+")
# config.unbind("-")
# config.unbind("=")
# config.bind("z+", "zoom-in")
# config.bind("z-", "zoom-out")
# config.bind("zz", "zoom")
config.bind("<Ctrl-j>", "hint links spawn -d mpv --force-window yes {hint-url}")
    

# config.unbind("O")
# config.unbind("T")
# config.unbind("th")
# config.unbind("tl")
# config.bind("O", "set-cmd-text :open {url:pretty}")
# config.bind("T", "set-cmd-text :open -t {url:pretty}")
# config.bind("t", "set-cmd-text -s :open -t")

# config.unbind("<ctrl+tab>")
# config.bind("<ctrl+tab>", "tab-next")
# config.bind("<ctrl+shift+tab>", "tab-prev")

config.unbind("ZQ")
config.unbind("ZZ")
config.unbind("<ctrl+q>")
config.bind("<ctrl+q>", "wq")

# History
config.set("completion.web_history.max_items", 0)
config.set("completion.cmd_history_max_items", 0)
# Privacy
config.set("content.private_browsing", False)
config.set("content.webgl", False, "*")
config.set("content.canvas_reading", False)
config.set("content.geolocation", False)
# config.set("content.webrtc_ip_handling_policy", "default-public-interface-only")
config.set("content.webrtc_ip_handling_policy", "disable-non-proxied-udp")
# config.set("timezone", "America/Los_Angeles")
# c.spellcheck.languages = ["en-GB", "es-ES"]

c.content.javascript.can_open_tabs_automatically = False
c.content.javascript.enabled = True

# Aliases for commands. The keys of the given dictionary are the
# aliases, while the values are the commands they map to.
c.aliases = {
    "w": "session-save",
    "wq": "quit --save",
    "mpv": "spawn -d mpv --force-window=immediate {url}",
    "nicehash": "spawn --userscript nicehash",
    "pass": "spawn -d pass -c",
    "yt": "open http://127.0.0.1:9010",
    "yt-wl": "open http://127.0.0.1:9010/https://www.youtube.com/playlists/Watch%20Later",
    "yt-rl": "open http://127.0.0.1:9010/https://www.youtube.com/playlists/Remember%20Linux",
    "yt-l": "open http://127.0.0.1:9010/https://www.youtube.com/playlists/Learning",
    "bw": "open https://vault.bitwarden.com/#/login",
    "ru": "open https://www.reddit.com/r/unixporn/",
    "rn": "open https://www.reddit.com/r/neovim/",
    "rc": "open https://www.reddit.com/r/commandline/"
}

# c.colors.webpage.darkmode.enabled=True

# Always restore open sites when qutebrowser is reopened.
c.auto_save.session = True

# Foreground color of the URL in the statusbar on successful load
# (https).
c.colors.statusbar.url.success.https.fg = "white"

# Background color of unselected tabs.
c.colors.tabs.even.bg = "silver"
c.colors.tabs.odd.bg = "gainsboro"

# Foreground color of unselected tabs.
c.colors.tabs.even.fg = "#666666"
c.colors.tabs.odd.fg = c.colors.tabs.even.fg

# The height of the completion, in px or as percentage of the window.
c.completion.height = "20%"

# Move on to the next part when there's only one possible completion
# left.
c.completion.quick = False

# When to show the autocompletion window.
# Valid values:
#   - always: Whenever a completion is available.
#   - auto: Whenever a completion is requested.
#   - never: Never.
c.completion.show = "auto"

# Whether quitting the application requires a confirmation.
# Valid values:
#   - always: Always show a confirmation.
#   - multiple-tabs: Show a confirmation if multiple tabs are opened.
#   - downloads: Show a confirmation if downloads are running
#   - never: Never show a confirmation.
c.confirm_quit = ["downloads"]

# Value to send in the `Accept-Language` header.
# Share the desktop language for websites too, without changing dictionary or
# keyboard configuration. Internal Qt dialogs inherit LANG from the session.
import json as _language_json
import os as _language_os
from pathlib import Path as _LanguagePath
try:
    _language_state = _LanguagePath(_language_os.environ.get("XDG_STATE_HOME", str(_LanguagePath.home() / ".local/state"))) / "hypr-language/current.json"
    _language_code = _language_json.loads(_language_state.read_text()).get("code")
    if _language_code == "es":
        c.content.headers.accept_language = "es-ES,es;q=0.9,en-GB;q=0.7,en;q=0.6"
    elif _language_code == "en_GB":
        c.content.headers.accept_language = "en-GB,en;q=0.9"
except (OSError, ValueError):
    pass

# The proxy to use. In addition to the listed values, you can use a
# `socks://...` or `http://...` URL.
# Valid values:
#   - system: Use the system wide proxy.
#   - none: Don"t use any proxy
c.content.proxy = "none"

# Validate SSL handshakes.
# Valid values:
#   - true
#   - false
#   - ask
# c.content.ssl_strict = True

# A list of user stylesheet filenames to use.
c.content.user_stylesheets = "user.css"

# The directory to save downloads to. If unset, a sensible os-specific
# default is used.
c.downloads.location.directory = "~/Downloads/"

# Prompt the user for the download location. If set to false,
# `downloads.location.directory` will be used.
c.downloads.location.prompt = False

# The editor (and arguments) to use for the `open-editor` command. `{}`
# gets replaced by the filename of the file to be edited.
c.editor.command = ["foot", "-e", "vim '{}'"]

monospace = "12px 'Bok MonteCarlo'"

# Font used in the completion categories.
c.fonts.completion.category = f"bold {monospace}"

# Font used in the completion widget.
c.fonts.completion.entry = monospace

# Font used for the debugging console.
c.fonts.debug_console = monospace

# Font used for the downloadbar.
c.fonts.downloads = monospace

# Font used in the keyhint widget.
c.fonts.keyhint = monospace

# Font used for error messages.
c.fonts.messages.error = monospace

# Font used for info messages.
c.fonts.messages.info = monospace

# Font used for warning messages.
c.fonts.messages.warning = monospace

# Font used for prompts.
c.fonts.prompts = monospace

# Font used in the statusbar.
c.fonts.statusbar = monospace

# Font used in the tab bar.
# c.fonts.tabs = monospace

# Font used for the hints.
c.fonts.hints = "bold 13px 'DejaVu Sans Mono'"

# Chars used for hint strings.
c.hints.chars = "asdfghjklie"

# Leave insert mode if a non-editable element is clicked.
c.input.insert_mode.auto_leave = True

# Automatically enter insert mode if an editable element is focused
# after loading the page.
c.input.insert_mode.auto_load = True

# Show a scrollbar.
c.scrolling.bar = "when-searching"

# Enable smooth scrolling for web pages. Note smooth scrolling does not
# work with the `:scroll-px` command.
c.scrolling.smooth = False

# Open new tabs (middleclick/ctrl+click) in the background.
c.tabs.background = True

# Behavior when the last tab is closed.
# Valid values:
#   - ignore: Don't do anything.
#   - blank: Load a blank page.
#   - startpage: Load the start page.
#   - default-page: Load the default page.
#   - close: Close the window.
c.tabs.last_close = "close"

# Padding around text for tabs
c.tabs.padding = {
    "left": 5,
    "right": 5,
    "top": 0,
    "bottom": 1,
}

# Which tab to select when the focused tab is removed.
# Valid values:
#   - prev: Select the tab which came before the closed one (left in horizontal, above in vertical).
#   - next: Select the tab which came after the closed one (right in horizontal, below in vertical).
#   - last-used: Select the previously selected tab.
c.tabs.select_on_remove = "prev"

# Width of the progress indicator (0 to disable).
#c.tabs.width.indicator = 0

# The page to open if :open -t/-b/-w is used without URL. Use
# `about:blank` for a blank page.
c.url.default_page = "about:blank"

# Definitions of search engines which can be used via the address bar.
# Maps a searchengine name (such as `DEFAULT`, or `ddg`) to a URL with a
# `{}` placeholder. The placeholder will be replaced by the search term,
# use `{{` and `}}` for literal `{`/`}` signs. The searchengine named
# `DEFAULT` is used when `url.auto_search` is turned on and something
# else than a URL was entered to be opened. Other search engines can be
# used by prepending the search engine name to the search term, e.g.
# `:open google qutebrowser`.
# c.url.searchengines = {'DEFAULT': 'http://localhost:8888?q={}'}
c.url.searchengines = {"DEFAULT": "https://www.google.fi/search?q={}"}

# The page(s) to open at the start.
# c.url.start_pages = "http://127.0.0.1:8888/search"
c.url.start_pages = "https://www.google.com"

# The format to use for the window title. The following placeholders are
# defined:
#   * `{perc}`: The percentage as a string like `[10%]`.
#   * `{perc_raw}`: The raw percentage, e.g. `10`
#   * `{title}`: The title of the current web page
#   * `{title_sep}`: The string ` - ` if a title is set, empty otherwise.
#   * `{id}`: The internal window ID of this window.
#   * `{scroll_pos}`: The page scroll position.
#   * `{host}`: The host of the current web page.
#   * `{backend}`: Either ''webkit'' or ''webengine''
#   * `{private}` : Indicates when private mode is enabled.
#c.window.title_format = "{private}{perc}{title}{title_sep}qutebrowser"

# Shared desktop palette
config.source(__import__('os').path.expanduser('~/.local/state/hypr-theme/generated/qutebrowser.py'))
