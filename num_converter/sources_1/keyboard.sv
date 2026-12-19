
module keyboard #(
    parameter integer CLK_FREQ = 12_000_000,
    parameter integer ROW_SCAN_US = 1000,
    parameter integer DEBOUNCE_FRAMES = 3
)(
    input  logic       clk,
    input  logic       rst,

    // Строки клавиатуры: FPGA -> клавиатура
    inout  wire [3:0]  rows,

    // Столбцы клавиатуры: клавиатура -> FPGA
    input  logic [3:0] cols,

    // Импульс обнаружения нажатия
    output logic       key_valid,
    output logic [3:0] key_code
);

    // Параметры таймеров

    localparam integer SCAN_DIV =
        (CLK_FREQ / 1000) * ROW_SCAN_US / 1000;

    localparam integer SCAN_WIDTH =
        (SCAN_DIV <= 1) ? 1 : $clog2(SCAN_DIV);

    localparam integer DEBOUNCE_WIDTH =
        (DEBOUNCE_FRAMES <= 1) ? 1 :
        $clog2(DEBOUNCE_FRAMES + 1);

    localparam logic [4:0] NO_KEY = 5'h10;


    // Внутренние регистры

    logic [SCAN_WIDTH-1:0] scan_counter;

    logic [1:0] row_index;

    // Синхронизация входов столбцов
    logic [3:0] cols_meta;
    logic [3:0] cols_sync;

    // Клавиша найденная в текущем полном цикле
    logic [4:0] frame_key;

    // Кандидат на устойчивое нажатие
    logic [4:0] candidate_key;

    logic [DEBOUNCE_WIDTH-1:0] debounce_counter;

    logic key_pressed;

    logic [4:0] sampled_key;


    // Управление строками клавиатуры
    // Активная строка = 1
    // Неактивные строки = Z
    // (такая схема описана в документации платы)

    genvar i;

    generate
        for (i = 0; i < 4; i = i + 1) begin : ROW_DRIVE

            assign rows[i] =
                (row_index == i) ? 1'b1 : 1'bz;

        end
    endgenerate


    // Декодирование клавиш
    //
    // Строки:
    // 0 - P10
    // 1 - R11
    // 2 - T12
    // 3 - R12
    //
    // Столбцы:
    // 0 - T13
    // 1 - R13
    // 2 - T14
    // 3 - R14

    function automatic logic [4:0] decode_key(
        input logic [1:0] row,
        input logic [3:0] column
    );

        begin

            case (row)

                2'd0: begin
                    case (column)
                        4'b0001: decode_key = 5'h1;
                        4'b0010: decode_key = 5'h2;
                        4'b0100: decode_key = 5'h3;
                        4'b1000: decode_key = 5'hA;
                        default: decode_key = NO_KEY;
                    endcase
                end

                2'd1: begin
                    case (column)
                        4'b0001: decode_key = 5'h4;
                        4'b0010: decode_key = 5'h5;
                        4'b0100: decode_key = 5'h6;
                        4'b1000: decode_key = 5'hB;
                        default: decode_key = NO_KEY;
                    endcase
                end

                2'd2: begin
                    case (column)
                        4'b0001: decode_key = 5'h7;
                        4'b0010: decode_key = 5'h8;
                        4'b0100: decode_key = 5'h9;
                        4'b1000: decode_key = 5'hC;
                        default: decode_key = NO_KEY;
                    endcase
                end

                2'd3: begin
                    case (column)
                        4'b0001: decode_key = 5'hE; // *
                        4'b0010: decode_key = 5'h0;
                        4'b0100: decode_key = 5'hF; // #
                        4'b1000: decode_key = 5'hD;
                        default: decode_key = NO_KEY;
                    endcase
                end

                default:
                    decode_key = NO_KEY;

            endcase

        end

    endfunction


    // Синхронизация входов столбцов

    always_ff @(posedge clk) begin

        if (rst) begin

            cols_meta <= 4'b0000;
            cols_sync <= 4'b0000;

        end else begin

            cols_meta <= cols;
            cols_sync <= cols_meta;

        end

    end


    // Определение нажатой клавиши в текущей строке
    

    // Индекс единственного активного бита в cols_sync
    logic [1:0] col_bit_index;

    always_comb begin
        if      (cols_sync[0]) col_bit_index = 2'd0;
        else if (cols_sync[1]) col_bit_index = 2'd1;
        else if (cols_sync[2]) col_bit_index = 2'd2;
        else                   col_bit_index = 2'd3;
    end

    always_comb begin

        sampled_key = frame_key;

        if (|cols_sync) begin

            // Матрица транспонирована (я хз че не так с этой платой)
            sampled_key = decode_key(
                col_bit_index,       
                4'b0001 << row_index 
            );

        end

    end


    // Основной автомат сканирования и подавления дребезга

    always_ff @(posedge clk) begin

        if (rst) begin

            scan_counter <= '0;
            row_index <= 2'd0;

            frame_key <= NO_KEY;
            candidate_key <= NO_KEY;

            debounce_counter <= '0;

            key_pressed <= 1'b0;

            key_valid <= 1'b0;
            key_code <= 4'd0;

        end else begin

            // По умолчанию импульс отсутствует
            key_valid <= 1'b0;


            // Таймер переключения строк

            if (scan_counter >= SCAN_DIV - 1) begin

                scan_counter <= '0;


                // Переход к следующей строке

                if (row_index == 2'd3) begin

                    row_index <= 2'd0;


                    // Полный цикл сканирования закончился

                    if (sampled_key == NO_KEY) begin

                        // Клавиша отпущена
                        candidate_key <= NO_KEY;

                        debounce_counter <= '0;

                        key_pressed <= 1'b0;

                    end else begin

                        // Клавиша совпадает с предыдущим кандидатом

                        if (sampled_key == candidate_key) begin

                            if (debounce_counter < DEBOUNCE_FRAMES)
                                debounce_counter <= debounce_counter + 1'b1;


                            // Клавиша удерживается достаточно долго
                            if (
                                debounce_counter >= DEBOUNCE_FRAMES - 1 &&
                                !key_pressed
                            ) begin

                                key_valid <= 1'b1;
                                key_code <= sampled_key[3:0];

                                key_pressed <= 1'b1;

                            end

                        end else begin

                            // Обнаружена новая клавиша
                            candidate_key <= sampled_key;

                            debounce_counter <= 1;

                        end

                    end


                    // Подготовка к следующему циклу
                    frame_key <= NO_KEY;

                end else begin

                    // Переход к следующей строке
                    row_index <= row_index + 1'b1;


                    // Сохраняем найденную клавишу
                    if (sampled_key != NO_KEY)
                        frame_key <= sampled_key;

                end

            end else begin

                scan_counter <= scan_counter + 1'b1;

            end

        end

    end

endmodule
