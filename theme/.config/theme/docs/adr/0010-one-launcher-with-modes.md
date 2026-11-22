# One launcher with modes, not a separate picker for each job

Everything found by typing goes through the UI host's launcher. Apps are the default mode, a `>` prefix lists commands, `:` lists emoji, and the clipboard history is a mode of its own. In apps mode, a maths expression is answered in the first row, and when no app matches, the last row searches the web. Each job could have had its own tool (an emoji picker, a clipboard menu, a calculator, a power menu), but each would bring its own window, its own key and its own look, and most would not be consumers. One launcher keeps one surface on the semantic palette and one way of typing, selecting and running.

## Consequences

- A new keyboard action becomes a `>` command or a mode, not a new surface. This is also how the repo's keyboard rule (`docs/adr/0006`) gives the keyboard what a sheet does.
- Commands that end the session (log out, reboot, power off) open the power overlay at that switch instead of acting, so hold to confirm still applies.
- There is no window-switching mode.
- The wallpaper picker stays its own surface: a wallpaper is chosen by looking at previews, not by typing.
