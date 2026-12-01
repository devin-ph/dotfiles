# One control centre for the quick controls

The bar's audio, network and battery controls form one cluster, and a click anywhere on it opens one sheet: the control centre. Its main page holds the controls reached most often: the Wi-Fi and Bluetooth tiles, volume, microphone and brightness, the battery and the performance profile. The tiles, the levels and the battery lead to their panels inside the same sheet, where the details live (networks and devices, outputs, inputs and app volumes, night light, the charge and its limit): a tile's icon disc is its switch and the rest of the tile opens its panel, a square beside each level opens Output, Input or Display, and the battery card opens its panel. No sheet has a close button. Notifications keep their own sheet, the notification centre, opened from the bell; now playing opens its own media sheet, the deck and the track's lyrics on its blurred artwork.

Before this, each bar control had its own sheet: media & audio (shared by now playing and audio), connections, and battery & performance. Most openings were for a level or a switch, yet each one landed on a sheet built for the details: the media deck crowded out the volume, and changing the volume, then the network, meant two sheets. Quick settings on Windows 11, GNOME and macOS settled on the same answer: one surface for the quick controls, with depth one step away.

## Considered Options

- Keep one sheet per bar control, with the details first: rejected. It is what made the common case slow.
- Put the notifications in the control centre too: rejected. Notifications are read, the controls are changed; mixing them made both lists longer, and the bell keeps its badge.
- The media deck as one of the control centre's panels: dropped while prototyping. Music is its own surface, tinted by its artwork, and a panel's header and ← led to controls that playing music does not need.

## Consequences

- ADR-0006 is unchanged: no key opens the control centre, and its controls stay reachable by name from the launcher.
- The connections and battery sheets are gone; their panels slide in on the control centre's own glass, so moving between the main page and a panel never shows two sheets at once. The media & audio sheet is gone too: sound lives in the Output and Input panels, music in the media sheet.
- The control centre, the notification centre and the media sheet share one glass: with one open, another's control slides its sheet in from that control's side while the glass springs to the new height and the bar's highlight moves along, on the same spring, so two of them never show at once.
- The cluster shares one highlight and one click; each icon keeps its own hint, and the audio icon still changes the volume with the wheel and mutes on a right click.
