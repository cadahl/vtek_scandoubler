# VTek ScanDoubler

Just want to hook up your vintage A500 / A1000 / A2000 to a VGA monitor?

Don't feel like spending hundreds of euros/dollars?

Don't want a bulky external box doing extra A2D and D2A conversion?

Don't want to modify the case of your Amiga (or have unsightly ribbon cables hanging out)?

...then maybe the VTek ScanDoubler is for you.

### What is it?
- It is a **simple, inexpensive scandoubler** for OCS/ECS Amigas, turning 15kHz into 31kHz, with support for interlaced modes (weave/bob).
- It is **designed for analog VGA monitors**. It should work with flat panels, but there are other, dedicated solutions for those.
- It is **internal**. The *main board* sits right between the socket and the Denise OCS/ECS (DIP) chip.
- It is **external**. The *vga adapter* plugs into the Amiga video connector.
- It is [**compact**](https://github.com/cadahl/vtek_scandoubler/blob/main/pics/compact.png). It [fits easily in the A500](https://github.com/cadahl/vtek_scandoubler/blob/main/pics/a500r3sketch.png) and should fit in [the A1000](https://github.com/cadahl/vtek_scandoubler/blob/main/pics/a1000asketch.png) and [the A2000](https://github.com/cadahl/vtek_scandoubler/blob/main/pics/a2000r6sketch.png) as well.
- It is **open**. The firmware/GAL source code is available here under a permissive license, and (when I get sick of building the things) the hardware design will be too.
- It is **human made**. It has taken time, determination, setbacks, retries and swearing to get here, and *that's how I like my hobbies*.
- It is **affordable**. TBA

### What is it **NOT**?
- It is **NOT** ideal for your 4K OLED.
- It is **NOT** a motion-compensating flicker-fixer in LACED modes. You will get 30Hz with combing artifacts on motion (weave), *OR* 60Hz with some flicker (bob).
- It is **NOT** a scaler/image processor with filters. Scanline gaps are an option, though.
- It is **NOT** for AGA Amigas.
- It is **NOT** for the A600, which has a surface-mount Denise (it would need to be socketed).
- It is **NOT** for the A3000, which has a built-in scandoubler already.
- It is **NOT** a corporate product with full support. This is just my hobby, but I will do what I can to help.

This project is still in progress but nearing completion.
More details to come.
