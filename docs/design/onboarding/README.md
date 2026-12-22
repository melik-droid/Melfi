# First launch objects

The three 3D objects of the first launch, our own models. `scene.py` draws them; the app ships the results from `assets/onboarding/`.

| NAME | Step | Object |
|---|---|---|
| `takvim` | Karşılama | a calendar with a lira coin |
| `zil` | Bildirim izni | a bell and a card |
| `cihaz` | Eşitleme | a computer and a phone |

## Render

From the repository root. The shipped pictures are 960 x 960 px.

```bash
python3.13 -m venv /tmp/art && /tmp/art/bin/pip install bpy
/tmp/art/bin/python docs/design/onboarding/scene.py takvim /tmp/takvim.png 960 128
cwebp -q 86 -alpha_q 95 /tmp/takvim.png -o assets/onboarding/takvim.webp
```

Render one object at a time and wait for it to finish: two renders at once on one GPU have given pictures with a broken background.

## Check the transparency

The objects sit on cobalt, light and dark backgrounds, so everything around them must be fully transparent. After each render, this must print `0` for the most opaque pixel on the picture's edge:

```bash
dwebp -quiet assets/onboarding/takvim.webp -pam -o /tmp/takvim.pam
python3 -c 'import sys
head, body = open(sys.argv[1], "rb").read().split(b"ENDHDR\n", 1)
w = int(head.split(b"WIDTH ")[1].split()[0])
a = body[3::4]
print(max(a[:w] + a[-w:] + a[::w] + a[w - 1::w]))' /tmp/takvim.pam
```

Then look at it on a dark background: a haze or a box around the object means the render has to be done again.
