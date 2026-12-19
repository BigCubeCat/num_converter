
module display_controller #(
    parameter integer CLK_FREQ = 12_000_000,
    parameter integer SCROLL_MS = 350
)(
    input  logic        clk,
    input  logic        rst,

    input  logic [63:0] display_hex,
    input  logic        display_valid,

    // Каждый 7сегментнвй индикатор занимает 8 бит (abcdefgh)
    output logic [31:0] seg
);

    localparam integer SCROLL_DIV =
        CLK_FREQ / 1000 * SCROLL_MS;

    localparam integer COUNTER_WIDTH =
        (SCROLL_DIV <= 1) ? 1 : $clog2(SCROLL_DIV);

    logic [COUNTER_WIDTH-1:0] scroll_counter;

    // Позиция начала отображаемого окна
    // 0..16 для 16-значного числа
    logic [4:0] scroll_pos;

    logic [4:0] digit_length;

    integer i;
    integer char_pos;

    logic [3:0] current_digit;


    // Определение количества значащих 16ричных цифр

    function automatic logic [4:0] get_length(
        input logic [63:0] value
    );

        integer j;
        logic [4:0] result;

        begin

            result = 1;

            // Ищем старший ненулевой разряд
            for (j = 0; j < 16; j = j + 1) begin

                if (value[j*4 +: 4] != 4'd0)
                    result = j + 1;

            end

            return result;

        end

    endfunction


    // Получение цифры по позиции слева направо

    function automatic logic [3:0] get_digit(
        input logic [63:0] value,
        input logic [4:0] length,
        input integer position
    );

        begin

            if (position < 0 || position >= length)
                return 4'h0;

            return value[(length - 1 - position) * 4 +: 4];

        end

    endfunction


    // Декодирование HEX -> семисегментный индикатор
    //
    // Формат: abcdefgh
    // Лог. 1 включает сегмент
    // h - десятичная точка (всегда выключена)


function automatic logic [7:0] hex_to_7seg(
    input logic [3:0] digit
);
    begin
        // bit 0 = a
        // bit 1 = b
        // bit 2 = c
        // bit 3 = d
        // bit 4 = e
        // bit 5 = f
        // bit 6 = g
        // bit 7 = h (decimal point)

        case (digit)
            4'h0: hex_to_7seg = 8'b00111111;
            4'h1: hex_to_7seg = 8'b00000110;
            4'h2: hex_to_7seg = 8'b01011011;
            4'h3: hex_to_7seg = 8'b01001111;
            4'h4: hex_to_7seg = 8'b01100110;
            4'h5: hex_to_7seg = 8'b01101101;
            4'h6: hex_to_7seg = 8'b01111101;
            4'h7: hex_to_7seg = 8'b00000111;
            4'h8: hex_to_7seg = 8'b01111111;
            4'h9: hex_to_7seg = 8'b01101111;

            4'hA: hex_to_7seg = 8'b01110111;
            4'hB: hex_to_7seg = 8'b01111100;
            4'hC: hex_to_7seg = 8'b00111001;
            4'hD: hex_to_7seg = 8'b01011110;
            4'hE: hex_to_7seg = 8'b01111001;
            4'hF: hex_to_7seg = 8'b01110001;

            default: hex_to_7seg = 8'b00000000;
        endcase
    end
endfunction


    // Вычисление количества цифр

    always_comb begin

        digit_length = get_length(display_hex);

    end


    // Таймер бегущей строки

    always_ff @(posedge clk) begin

        if (rst) begin

            scroll_counter <= '0;
            scroll_pos <= 5'd0;

        end else if (!display_valid || digit_length <= 4) begin

            scroll_counter <= '0;
            scroll_pos <= 5'd0;

        end else begin

            if (scroll_counter == SCROLL_DIV - 1) begin

                scroll_counter <= '0;

                // После последней цифры показываем 4 пустых
                // позиции, затем начинаем прокрутку заново
            if (scroll_pos >= digit_length + 5'd4)
                scroll_pos <= 5'd0;
            else
                scroll_pos <= scroll_pos + 1'b1;
                        end else begin 

                scroll_counter <= scroll_counter + 1'b1;

            end

        end

    end


    // Формирование четырех индикаторов

    always_comb begin

        seg = 32'd0;

        current_digit = 4'd0;
        char_pos = 0;

        if (display_valid) begin

            for (i = 0; i < 4; i = i + 1) begin

                if (digit_length <= 4) begin

                    // Короткое число  выравнивание вправо
                    char_pos = i - (4 - digit_length);

                end else begin

                    // Длинное число  бегущая строка
                    char_pos = scroll_pos + i;

                end

                if (char_pos >= 0 && char_pos < digit_length) begin

                    current_digit = get_digit(
                        display_hex,
                        digit_length,
                        char_pos
                    );

                    seg[i*8 +: 8] = hex_to_7seg(current_digit);

                end else begin

                    // Пустой индикатор
                    seg[i*8 +: 8] = 8'b00000000;

                end

            end

        end

    end

endmodule
