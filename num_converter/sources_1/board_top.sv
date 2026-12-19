
module board_top (
    input  logic clk_12mhz,
    input  logic reset_n,

    inout  wire [3:0] keypad_rows,
    input  logic [3:0] keypad_cols,

    output logic [31:0] seg
);

    logic rst_meta;
    logic rst_sync;
    logic rst;

    logic key_valid;
    logic [3:0] key_code;

    logic [63:0] display_hex;
    logic display_valid;
    logic [4:0] digits_entered;


    // Reset synchronizer

    always_ff @(posedge clk_12mhz or negedge reset_n) begin
        if (!reset_n) begin
            rst_meta <= 1'b0;
            rst_sync <= 1'b0;
        end else begin
            rst_meta <= 1'b1;
            rst_sync <= rst_meta;
        end
    end

    assign rst = !rst_sync;


    // Keyboard

    keyboard u_keyboard (
        .clk       (clk_12mhz),
        .rst       (rst),
        .rows      (keypad_rows),
        .cols      (keypad_cols),
        .key_valid (key_valid),
        .key_code  (key_code)
    );


    // State machine + processor

    state_machine u_state_machine (
        .clk            (clk_12mhz),
        .rst            (rst),

        .key_valid      (key_valid),
        .key_code       (key_code),

        .display_hex    (display_hex),
        .display_valid  (display_valid),
        .digits_entered (digits_entered)
    );


    // Display controller

    display_controller u_display (
        .clk           (clk_12mhz),
        .rst           (rst),

        .display_hex   (display_hex),
        .display_valid (display_valid),

        .seg           (seg)
    );

endmodule
