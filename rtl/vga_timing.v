`timescale 1ns / 1ps
// VGA timing generator.
//
// Counts pixels and lines and produces the sync pulses. Everything runs on
// the system clock; `pix_en` is a one-cycle pulse per pixel, so no derived
// clock is needed. Default parameters give 640x480 at 60 Hz (25 MHz pixel
// rate, negative sync pulses).
//
// The counters start at the first visible pixel: each line is visible area,
// front porch, sync pulse, back porch. All outputs are registered and refer
// to the same pixel.
module vga_timing #(
    parameter H_VISIBLE     = 640,
    parameter H_FRONT_PORCH = 16,
    parameter H_SYNC        = 96,
    parameter H_BACK_PORCH  = 48,
    parameter V_VISIBLE     = 480,
    parameter V_FRONT_PORCH = 10,
    parameter V_SYNC        = 2,
    parameter V_BACK_PORCH  = 33,
    parameter SYNC_ACTIVE   = 1'b0       // 640x480 uses negative sync
) (
    input  wire       clk,
    input  wire       pix_en,
    output reg        hsync    = ~SYNC_ACTIVE,
    output reg        vsync    = ~SYNC_ACTIVE,
    output reg        video_on = 1'b0,   // high inside the visible area
    output reg  [9:0] x        = 10'd0,  // pixel column, valid when video_on
    output reg  [9:0] y        = 10'd0   // pixel row, valid when video_on
);

    localparam H_TOTAL      = H_VISIBLE + H_FRONT_PORCH + H_SYNC + H_BACK_PORCH;
    localparam V_TOTAL      = V_VISIBLE + V_FRONT_PORCH + V_SYNC + V_BACK_PORCH;
    localparam H_SYNC_START = H_VISIBLE + H_FRONT_PORCH;
    localparam V_SYNC_START = V_VISIBLE + V_FRONT_PORCH;

    reg [9:0] h_count = 10'd0;
    reg [9:0] v_count = 10'd0;

    // Pixel and line counters
    always @(posedge clk) begin
        if (pix_en) begin
            if (h_count == H_TOTAL - 1) begin
                h_count <= 10'd0;
                v_count <= (v_count == V_TOTAL - 1) ? 10'd0 : v_count + 10'd1;
            end else begin
                h_count <= h_count + 10'd1;
            end
        end
    end

    // Registered outputs for the current pixel
    always @(posedge clk) begin
        if (pix_en) begin
            hsync    <= (h_count >= H_SYNC_START && h_count < H_SYNC_START + H_SYNC) ? SYNC_ACTIVE : ~SYNC_ACTIVE;
            vsync    <= (v_count >= V_SYNC_START && v_count < V_SYNC_START + V_SYNC) ? SYNC_ACTIVE : ~SYNC_ACTIVE;
            video_on <= (h_count < H_VISIBLE) && (v_count < V_VISIBLE);
            x        <= h_count;
            y        <= v_count;
        end
    end

endmodule
