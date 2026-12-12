`timescale 1ns / 1ps
// Monitor test patterns for a 640x480 screen with 8-bit colour (RGB 3-3-2).
//
//   sel  pattern            used to check
//   ---  -----------------  ------------------------------------------------
//    0   colour bars        colour reproduction, channel wiring
//    1   colour gradients   brightness steps of each channel
//    2   grid (32 px)       geometry, linearity, focus
//    3   checkerboard       sharpness, pixel clock phase
//    4   border and cross   picture position, overscan, centring
//    5   solid white        uniformity, dead pixels
//    6   solid black        backlight bleed, stuck pixels
//    7   red/green/blue     dead sub-pixels in each channel
//
// Purely combinational; the top level registers the result.
module test_pattern (
    input  wire [2:0] sel,
    input  wire [9:0] x,               // 0-639
    input  wire [9:0] y,               // 0-479
    output reg  [2:0] red,
    output reg  [2:0] green,
    output reg  [1:0] blue
);

    // Colours as {red, green, blue}
    localparam [7:0] WHITE   = {3'd7, 3'd7, 2'd3};
    localparam [7:0] YELLOW  = {3'd7, 3'd7, 2'd0};
    localparam [7:0] CYAN    = {3'd0, 3'd7, 2'd3};
    localparam [7:0] GREEN   = {3'd0, 3'd7, 2'd0};
    localparam [7:0] MAGENTA = {3'd7, 3'd0, 2'd3};
    localparam [7:0] RED     = {3'd7, 3'd0, 2'd0};
    localparam [7:0] BLUE    = {3'd0, 3'd0, 2'd3};
    localparam [7:0] BLACK   = 8'd0;

    // Which of eight 80-pixel columns x falls in (0-7)
    reg [2:0] column;
    always @(*) begin
        if      (x < 10'd80)  column = 3'd0;
        else if (x < 10'd160) column = 3'd1;
        else if (x < 10'd240) column = 3'd2;
        else if (x < 10'd320) column = 3'd3;
        else if (x < 10'd400) column = 3'd4;
        else if (x < 10'd480) column = 3'd5;
        else if (x < 10'd560) column = 3'd6;
        else                  column = 3'd7;
    end

    reg [7:0] bar_colour;
    always @(*) begin
        case (column)
            3'd0:    bar_colour = WHITE;
            3'd1:    bar_colour = YELLOW;
            3'd2:    bar_colour = CYAN;
            3'd3:    bar_colour = GREEN;
            3'd4:    bar_colour = MAGENTA;
            3'd5:    bar_colour = RED;
            3'd6:    bar_colour = BLUE;
            default: bar_colour = BLACK;
        endcase
    end

    // Gradients: red, green and blue bands, each stepping from dark to full
    reg [7:0] gradient_colour;
    always @(*) begin
        if (y < 10'd160)      gradient_colour = {column, 3'd0, 2'd0};
        else if (y < 10'd320) gradient_colour = {3'd0, column, 2'd0};
        else                  gradient_colour = {3'd0, 3'd0, column[2:1]};
    end

    wire grid_line   = (x[4:0] == 5'd0) || (y[4:0] == 5'd0) || (x == 10'd639) || (y == 10'd479);
    wire checker_square     = x[5] ^ y[5];
    wire border      = (x == 10'd0) || (x == 10'd639) || (y == 10'd0) || (y == 10'd479);
    wire centre      = (x == 10'd319) || (x == 10'd320) || (y == 10'd239) || (y == 10'd240);

    reg [7:0] thirds_colour;
    always @(*) begin
        if (x < 10'd213)      thirds_colour = RED;
        else if (x < 10'd426) thirds_colour = GREEN;
        else                  thirds_colour = BLUE;
    end

    reg [7:0] colour;
    always @(*) begin
        case (sel)
            3'd0:    colour = bar_colour;
            3'd1:    colour = gradient_colour;
            3'd2:    colour = grid_line ? WHITE : BLACK;
            3'd3:    colour = checker_square ? WHITE : BLACK;
            3'd4:    colour = (border || centre) ? WHITE : BLACK;
            3'd5:    colour = WHITE;
            3'd6:    colour = BLACK;
            default: colour = thirds_colour;
        endcase
        {red, green, blue} = colour;
    end

endmodule
