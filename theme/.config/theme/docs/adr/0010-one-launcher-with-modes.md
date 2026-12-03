# One launcher with modes, not a separate picker for each job

Everything found by typing goes through the UI host's launcher. Apps are the default mode, a `>` prefix lists commands, `:` lists emoji, and the clipboard history is a mode of its own. In apps mode, a maths expression is answered in the first row, and when no app matches, the last row searches the web. Each job could have had its own tool (an emoji picker, a clipboard menu, a calculator, a power menu), but each would bring its own window, its own key and its own look, and most would not be consumers. One launcher keeps one surface on the semantic palette and one way of typing, selecting and running.

## Consequences

- A new keyboard action becomes a `>` command or a mode, not a new surface. This is also how the repo's keyboard rule (`docs/adr/0006`) gives the keyboard what a sheet does.
- Commands that end the session (log out, reboot, power off) open the power overlay at that switch instead of acting, so hold to confirm still applies.
- There is no window-switching mode.
- The wallpaper picker stays its own surface: a wallpaper is chosen by looking at previews, not by typing.
- _Amended 2026-12-02:_ the launcher has no commands and no calculator any more: the bar, its sheets, the keys and the power overlay already do what the commands did. Its modes are apps (still ending in the web row), the clipboard history and emoji, each opened by its own key; there are no prefixes, and the search box names the mode. Apps are laid out as a grid. A clipboard entry can be pinned: cliphist has no pins, so a pinned entry and its content are kept in the UI host's state beside it, listed first, and outlive the 200 limit and a wipe. Enter on an emoji types it into the window that had the keyboard (`wtype`, once the launcher has let go of the keyboard; copied when `wtype` is missing), and an emoji that comes in skin tones offers them first. The first consequence above is void: a new keyboard action is a key or a surface under `docs/adr/0006`, and the second went with the commands.
- _Amended 2026-12-03:_ emoji no longer offer skin tones: each is listed once, in its default colour, and Enter types it straight away.
