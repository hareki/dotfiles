# Maple Mono

My build options for [Maple Mono](https://github.com/subframe7536/maple-font), kept in `config.json`:

- **Unhinted**: hinting is for low-resolution displays
- **Nerd Font icons**
- **`cv01`**: normalized special symbols (`@ $ & % Q => ->`)

To install or update, set the tag to the [release](https://github.com/subframe7536/maple-font/releases) you want:

```sh
git clone --depth 1 -b v8.0 https://github.com/subframe7536/maple-font
cd maple-font
jq -s '.[0] * .[1]' config.json ~/.config/maple-font/config.json >merged.json
mv merged.json config.json
uv run build.py --format ttf
cp fonts/NF/*.ttf ~/Library/Fonts/
```
