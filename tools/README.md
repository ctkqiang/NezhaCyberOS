# Tools

`wallpaper.py` renders the original Nezha Cyber OS artwork used by the ISO and
the project page. It needs Pillow and NumPy, plus two open fonts:

```sh
python3 -m pip install pillow numpy

mkdir -p /tmp/nezha-fonts
curl -L -o /tmp/nezha-fonts/MaShanZheng-Regular.ttf \
  https://raw.githubusercontent.com/google/fonts/main/ofl/mashanzheng/MaShanZheng-Regular.ttf
curl -L -o /tmp/nezha-fonts/JetBrainsMono-Regular.ttf \
  https://raw.githubusercontent.com/JetBrains/JetBrainsMono/master/fonts/ttf/JetBrainsMono-Regular.ttf

python3 tools/wallpaper.py
```

It writes:

- `config/includes.chroot/usr/share/backgrounds/nezha/nezha-lotus.png`
  (2560x1600, shipped in the image)
- `docs/assets/nezha-hero.webp` and `docs/assets/nezha-hero.jpg`
  (page assets)

The artwork is original. It is inspired by Nezha mythology and the visual
language of the Nezha films, but uses no film assets.
