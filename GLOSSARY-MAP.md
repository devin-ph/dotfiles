# Glossary Map

## Contexts

- [Dotfiles](./GLOSSARY.md): how configs, packages and the system config are laid out and installed
- [Desktop Theme System](./theme/.config/theme/GLOSSARY.md): how a wallpaper becomes a light or dark semantic palette and moves every consumer along one transition clock
- [UI host (quickshell)](./quickshell/.config/quickshell/GLOSSARY.md): the bar, sheets, overlays, notifications, launcher, wallpaper picker and capture surfaces

## Relationships

- **Dotfiles → Desktop Theme System**: a **Config** may declare itself a theme **Consumer**
- **Desktop Theme System → UI host**: publishes the **Semantic palette**, **Polarity**, **Surface policy** and **Transition clock**; the **UI host** animates along them
- **Desktop Theme System → Login screen & Lock screen**: supplies the **Wallpaper**, **Polarity** and **Semantic palette** to both surfaces
