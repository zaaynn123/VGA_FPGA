# VGA Monitor Test Pattern Generator on FPGA (Nexys 3, Spartan-6)

[![simulation](https://github.com/zaaynn123/VGA_FPGA/actions/workflows/sim.yml/badge.svg)](https://github.com/zaaynn123/VGA_FPGA/actions/workflows/sim.yml)

A VGA test pattern generator in Verilog for the Digilent **Nexys 3** board (Xilinx Spartan-6 XC6SLX16). It drives any VGA monitor or projector at **640×480 @ 60 Hz**. Three slide switches choose one of eight standard test patterns, of the kind used to check a display's colours, geometry, sharpness and dead pixels.

![The eight test patterns](docs/patterns.png)

*All eight patterns, captured from the testbench simulation.*

## Patterns

| SW2 SW1 SW0 | Pattern | Use |
|---|---|---|
| 0 0 0 | Colour bars | Colour reproduction; a missing colour shows a broken R, G or B line |
| 0 0 1 | Gradients | Brightness steps of each channel (8 red, 8 green, 4 blue levels) |
| 0 1 0 | Grid, 32 px | Geometry, linearity and focus |
| 0 1 1 | Checkerboard, 32 px | Sharpness; on LCDs, adjusting the clock phase until it is crisp |
| 1 0 0 | Border and centre cross | Picture position, overscan and centring |
| 1 0 1 | White | Brightness uniformity, dead (dark) pixels |
| 1 1 0 | Black | Backlight bleed, stuck (lit) pixels |
| 1 1 1 | Red / green / blue | Dead sub-pixels in each colour channel |

A new switch setting takes effect at the start of the next frame, so the screen never shows two patterns at once.

## Design

```
 clk (100 MHz) ──▶ ÷4 pixel enable (25 MHz)
                          │
                          ▼
                     vga_timing ──── x, y ────▶ test_pattern ◀── pattern select
                          │                          │               ▲
                    hsync, vsync,                   RGB              │
                      video_on                       │        SW2-SW0, synchronised,
                          │                          ▼        updated during vsync
                          └──────────────────▶ output registers ──▶ VGA pins
                                               (black when not video_on)
```

| Module | Function |
|---|---|
| `rtl/vga_top.v` | Top level: pixel enable, switch synchroniser, frame-boundary pattern update, output registers |
| `rtl/vga_timing.v` | Pixel and line counters, sync pulses, visible-area flag and pixel coordinates; parameterised for other resolutions |
| `rtl/test_pattern.v` | The eight patterns, computed from the pixel position |

Design choices:

- **One clock.** All logic runs on the board's 100 MHz clock with a one-in-four pixel enable. A clock made by dividing in logic would use general routing in the FPGA, adding skew and making timing analysis unreliable.
- **Registered outputs.** Sync and colour pins change together and are free of glitches.
- **Safe switch input.** The switches are asynchronous to the clock, so they pass through a two-flip-flop synchroniser. The pattern only changes during the vertical sync pulse.
- **Standard timing.** Active-low sync pulses, and black during blanking, which monitors use to measure the black level.

### 640×480 @ 60 Hz timing

Pixel clock 25 MHz (the standard is 25.175 MHz; monitors accept 25 MHz).

| | Visible | Front porch | Sync pulse | Back porch | Total |
|---|---|---|---|---|---|
| Horizontal (pixels) | 640 | 16 | 96 | 48 | 800 |
| Vertical (lines) | 480 | 10 | 2 | 33 | 525 |

## Verification

`sim/vga_top_tb.v` is a self-checking testbench that watches only the output pins, as a monitor would. It runs through all eight patterns and checks:

- hsync period (800 pixels) and active-low pulse width (96 pixels)
- vsync period (525 lines) and active-low pulse width (2 lines)
- colour is black in every blanking pixel
- every visible pixel of every pattern, against a reference model written separately from the design (about 2.5 million pixels)
- no tearing: the switches change halfway down each frame, and the new pattern must not appear until the next frame

It also writes one frame of each pattern to `build/pattern_<n>.ppm`; the gallery above is made from them.

```sh
make test     # needs Icarus Verilog: sudo apt install iverilog
```

GitHub Actions runs the testbench on every push.

## Building for the board

1. In Xilinx ISE 14.7, create a project for **XC6SLX16, CSG324, speed −3**.
2. Add the three files in `rtl/` and set `vga_top` as the top module.
3. Add `constraints/nexys3.ucf`.
4. Generate the programming file and load it with Digilent Adept or iMPACT.
5. Connect a monitor to the VGA port and use SW2-SW0 to choose a pattern.

## Hardware

| Signal | Nexys 3 pin |
|---|---|
| 100 MHz clock | V10 |
| SW2, SW1, SW0 | V9, T9, T10 |
| Red[2:0] | N7, V7, U7 |
| Green[2:0] | V6, T6, P8 |
| Blue[1:0] | T7, R7 |
| HSYNC / VSYNC | N6 / P7 |

The board turns the 8 colour bits into analogue levels with a resistor network, giving 256 colours.

## Licence

[MIT](LICENSE)
