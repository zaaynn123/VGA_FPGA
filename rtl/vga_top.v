`timescale 1ns / 1ps
// VGA monitor test pattern generator for the Digilent Nexys 3
// (Spartan-6 XC6SLX16).
//
// Outputs 640x480 at 60 Hz. Switches SW2-SW0 choose one of eight test
// patterns (see test_pattern.v). The board's 100 MHz clock drives all logic;
// a 25 MHz pixel enable replaces a divided clock.
module vga_top (
    input  wire       clk,               // 100 MHz
    input  wire [2:0] sw,                // pattern select
    output reg        hsync = 1'b1,
    output reg        vsync = 1'b1,
    output reg  [2:0] red   = 3'd0,
    output reg  [2:0] green = 3'd0,
    output reg  [1:0] blue  = 2'd0
);

    // One-cycle pixel enable every 4 clocks: 100 MHz / 4 = 25 MHz
    reg [1:0] div_count = 2'd0;
    wire      pix_en    = (div_count == 2'd3);

    always @(posedge clk) begin
        div_count <= div_count + 2'd1;
    end

    wire       timing_hsync;
    wire       timing_vsync;
    wire       video_on;
    wire [9:0] x;
    wire [9:0] y;

    vga_timing timing (
        .clk     (clk),
        .pix_en  (pix_en),
        .hsync   (timing_hsync),
        .vsync   (timing_vsync),
        .video_on(video_on),
        .x       (x),
        .y       (y)
    );

    // The switches are asynchronous: two flip-flops bring them into the
    // clock domain. The pattern only changes during the vertical sync pulse,
    // so a frame never shows two patterns.
    reg [2:0] sw_meta = 3'd0;
    reg [2:0] sw_sync = 3'd0;
    reg [2:0] pattern = 3'd0;

    always @(posedge clk) begin
        sw_meta <= sw;
        sw_sync <= sw_meta;
        if (pix_en && !timing_vsync)
            pattern <= sw_sync;
    end

    wire [2:0] pattern_red;
    wire [2:0] pattern_green;
    wire [1:0] pattern_blue;

    test_pattern patterns (
        .sel  (pattern),
        .x    (x),
        .y    (y),
        .red  (pattern_red),
        .green(pattern_green),
        .blue (pattern_blue)
    );

    // Output registers: no glitches on the pins, and colour is black
    // outside the visible area as the VGA standard requires.
    always @(posedge clk) begin
        if (pix_en) begin
            hsync <= timing_hsync;
            vsync <= timing_vsync;
            red   <= video_on ? pattern_red   : 3'd0;
            green <= video_on ? pattern_green : 3'd0;
            blue  <= video_on ? pattern_blue  : 2'd0;
        end
    end

endmodule
