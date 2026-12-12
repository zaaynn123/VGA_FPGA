`timescale 1ns / 1ps
// Self-checking testbench for vga_top.
//
// Checks the outputs against the 640x480 @ 60 Hz standard using only the
// pins, as a monitor would see them:
//   - hsync: 800-pixel period, 96-pixel active-low pulse
//   - vsync: 525-line period, 2-line active-low pulse
//   - colour is black everywhere outside the visible area
//   - every visible pixel of all eight patterns matches the expected picture
//   - a switch change in the middle of a frame only takes effect at the next
//     frame (no tearing)
// One frame of each pattern is written to pattern_<n>.ppm for viewing.
//
// Run: iverilog -g2005 -o vga_tb sim/vga_top_tb.v rtl/*.v && vvp vga_tb
module vga_top_tb;

    // 640x480 @ 60 Hz, positions measured from the falling (leading) sync edges
    localparam H_TOTAL = 800, H_PULSE = 96, H_START = 96 + 48, H_VISIBLE = 640;
    localparam V_TOTAL = 525, V_PULSE = 2,  V_START = 2 + 33,  V_VISIBLE = 480;

    reg clk = 1'b0;
    always #5 clk = ~clk;                // 100 MHz

    reg  [2:0] sw = 3'd0;
    wire       hsync, vsync;
    wire [2:0] red, green;
    wire [1:0] blue;

    vga_top dut (
        .clk  (clk),
        .sw   (sw),
        .hsync(hsync),
        .vsync(vsync),
        .red  (red),
        .green(green),
        .blue (blue)
    );

    // Expected pictures, written independently of rtl/test_pattern.v
    function [7:0] rgb(input integer r, input integer g, input integer b);
        rgb = {r[2:0], g[2:0], b[1:0]};
    endfunction

    function [7:0] expected_rgb(input integer sel, input integer x, input integer y);
        integer column;
        begin
            column = x / 80;
            case (sel)
                0: case (column)                                 // colour bars
                       0: expected_rgb = rgb(7, 7, 3);           // white
                       1: expected_rgb = rgb(7, 7, 0);           // yellow
                       2: expected_rgb = rgb(0, 7, 3);           // cyan
                       3: expected_rgb = rgb(0, 7, 0);           // green
                       4: expected_rgb = rgb(7, 0, 3);           // magenta
                       5: expected_rgb = rgb(7, 0, 0);           // red
                       6: expected_rgb = rgb(0, 0, 3);           // blue
                       default: expected_rgb = rgb(0, 0, 0);     // black
                   endcase
                1: if (y < 160)      expected_rgb = rgb(column, 0, 0);       // gradients
                   else if (y < 320) expected_rgb = rgb(0, column, 0);
                   else              expected_rgb = rgb(0, 0, column / 2);
                2: expected_rgb = (x % 32 == 0 || y % 32 == 0 || x == 639 || y == 479)   // grid
                                  ? rgb(7, 7, 3) : 8'd0;
                3: expected_rgb = (((x / 32) + (y / 32)) % 2 == 1) ? rgb(7, 7, 3) : 8'd0; // checkerboard
                4: expected_rgb = (x == 0 || x == 639 || y == 0 || y == 479 ||           // border, cross
                                   x == 319 || x == 320 || y == 239 || y == 240) ? rgb(7, 7, 3) : 8'd0;
                5: expected_rgb = rgb(7, 7, 3);                                          // white
                6: expected_rgb = 8'd0;                                                  // black
                default: expected_rgb = (x < 213) ? rgb(7, 0, 0)                         // thirds
                                      : (x < 426) ? rgb(0, 7, 0) : rgb(0, 0, 3);
            endcase
        end
    endfunction

    integer errors = 0;
    integer px = 0;                      // pixels since the last hsync falling edge
    integer line = 0;                    // hsync falling edges since the last vsync falling edge
    integer hsync_low = 0, vsync_low = 0;
    integer hsync_period = 0, vsync_period = 0;
    integer frames = 0, checked_visible = 0, checked_blank = 0;
    integer expected_pattern = -1;       // pattern the current frame must show
    integer patterns_done = 0;
    reg     prev_hsync = 1'b1, prev_vsync = 1'b1;
    reg     h_locked = 1'b0, v_locked = 1'b0;
    reg [7:0] frame [0:H_VISIBLE * V_VISIBLE - 1];

    task fail(input [8*48-1:0] what, input integer got, input integer want);
        begin
            errors = errors + 1;
            if (errors <= 10)
                $display("FAIL %0s: got %0d, expected %0d (line %0d, pixel %0d)", what, got, want, line, px);
        end
    endtask

    // Sample the pins once per pixel, as the monitor would
    always @(posedge clk) begin
        if (dut.pix_en) begin
            // hsync: leading edge, period and pulse width
            hsync_period = hsync_period + 1;
            if (!hsync) hsync_low = hsync_low + 1;
            if (prev_hsync && !hsync) begin
                if (h_locked && hsync_period != H_TOTAL) fail("hsync period (pixels)", hsync_period, H_TOTAL);
                hsync_period = 0;
                px = 0;
                line = line + 1;
                h_locked = 1'b1;
            end else begin
                px = px + 1;
            end
            if (!prev_hsync && hsync) begin
                if (hsync_low != H_PULSE) fail("hsync pulse width (pixels)", hsync_low, H_PULSE);
                hsync_low = 0;
            end

            // vsync: leading edge, period and pulse width
            vsync_period = vsync_period + 1;
            if (!vsync) vsync_low = vsync_low + 1;
            if (prev_vsync && !vsync) begin
                if (v_locked && vsync_period != H_TOTAL * V_TOTAL)
                    fail("vsync period (pixels)", vsync_period, H_TOTAL * V_TOTAL);
                if (v_locked) frames = frames + 1;
                vsync_period = 0;
                line = 0;
                v_locked = 1'b1;
            end
            if (!prev_vsync && vsync) begin
                if (vsync_low != V_PULSE * H_TOTAL) fail("vsync pulse width (pixels)", vsync_low, V_PULSE * H_TOTAL);
                vsync_low = 0;
            end
            prev_hsync = hsync;
            prev_vsync = vsync;

            // Colour: picture inside the visible area, black outside
            if (h_locked && v_locked) begin
                if (px >= H_START && px < H_START + H_VISIBLE && line >= V_START && line < V_START + V_VISIBLE) begin
                    if (px == H_START && line == V_START) begin
                        // First pixel of a frame: the previous frame is complete
                        if (expected_pattern >= 0) begin
                            write_frame(expected_pattern);
                            patterns_done = patterns_done + 1;
                        end
                        expected_pattern = sw;
                    end
                    if (expected_pattern >= 0) begin
                        if ({red, green, blue} !== expected_rgb(expected_pattern, px - H_START, line - V_START))
                            fail("visible pixel RGB332", {red, green, blue},
                                 expected_rgb(expected_pattern, px - H_START, line - V_START));
                        frame[(line - V_START) * H_VISIBLE + (px - H_START)] = {red, green, blue};
                        checked_visible = checked_visible + 1;
                    end
                    // Halfway down the frame, select the next pattern. It must
                    // not appear until the next frame.
                    if (px == H_START && line == V_START + V_VISIBLE / 2 && expected_pattern >= 0)
                        sw <= expected_pattern + 1;
                end else begin
                    if ({red, green, blue} !== 8'd0) fail("blanking RGB (must be black)", {red, green, blue}, 0);
                    checked_blank = checked_blank + 1;
                end
            end
        end
    end

    // Write the captured frame as a PPM image
    task write_frame(input integer index);
        integer f, i;
        reg [8*16-1:0] name;
        begin
            $sformat(name, "pattern_%0d.ppm", index);
            f = $fopen(name, "w");
            $fwrite(f, "P3\n%0d %0d\n255\n", H_VISIBLE, V_VISIBLE);
            for (i = 0; i < H_VISIBLE * V_VISIBLE; i = i + 1)
                $fwrite(f, "%0d %0d %0d\n", frame[i][7:5] * 255 / 7, frame[i][4:2] * 255 / 7, frame[i][1:0] * 255 / 3);
            $fclose(f);
        end
    endtask

    initial begin
        // Run until a full frame of every pattern has been checked
        wait (patterns_done == 8);
        $display("checked %0d patterns: %0d visible pixels, %0d blanking pixels",
                 patterns_done, checked_visible, checked_blank);
        if (errors == 0 && checked_visible >= 8 * H_VISIBLE * V_VISIBLE) begin
            $display("PASS");
        end else begin
            $display("FAILED with %0d errors", errors);
            $fatal(1);
        end
        $finish;
    end

    // Safety net: eleven frames at 16.8 ms each
    initial begin
        #185_000_000;
        $display("FAILED: timeout, no stable sync found");
        $fatal(1);
    end

endmodule
