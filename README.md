# VTek ScanDoubler

Just want to hook up your vintage A500 / A1000 / A2000 to a VGA monitor?

Don't feel like spending hundreds of euros/dollars on it?

Don't want to modify the case of your Amiga (or have unsightly ribbon cables hanging out)?

...then maybe the VTek ScanDoubler is for you.

### What is it?
- It is a **simple, inexpensive scandoubler** for OCS/ECS Amigas, turning 15kHz into 31kHz, with support for interlaced modes (weave/bob).
- It is **designed for analog VGA monitors**. It *might* work with flat panels but this is not the priority.
- It is **internal**. The *main board* sits between the socket and the Denise OCS/ECS (DIP) chip.
- It is **external**. The *vga adapter* plugs into the Amiga video connector and turns it into a female 15-pin VGA connector.
- It is **compact**. It [fits easily in the A500](https://github.com/cadahl/vtek_scandoubler/blob/598e6712a6a054a14e083fd9ff07340b41feac57/pics/compact.png) on top of Denise extending back just barely touching the "Vidiot", and should fit in A1000/A2000 as well.
- It is **open**. The firmware/GAL source code is available under a permissive license, and (when I get sick of building the things) the hardware design will be too.
- It is **human made**. It has taken me time, determination, learning, backtracking, retrying and swearing, and *that's how I like it*. We all have our quirks and this is mine.

### What is it **NOT**?
- It is **NOT** ideal for your 4K OLED.
- It is **NOT** a full motion-compensating flicker-fixer for LACED modes. You will get 30Hz with combing on the mouse pointer (weave), OR 60Hz with flicker (bob).
- It is **NOT** a scaler/image processor with filters. Scanline gaps are an option, though.
- It is **NOT** for AGA Amigas.
- It is **NOT** for the A600, which has a surface-mount Denise (it would need to be socketed).
- It is **NOT** for the A3000, which has a built-in scandoubler already.
- It is **NOT** expensive!

This project is still in progress but nearing completion. More details to come.
