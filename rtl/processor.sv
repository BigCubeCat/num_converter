
module processor (
    input logic clk,
    input logic rst,

    // Импульс запуска: вычисление по фронту 0 -> 1
    input logic run,

    // Основание входной системы:
    // 00 - 2, 01 - 8, 10 - 10
    input logic [1:0] input_base,

    // Входное число: 16 цифр по 4 бита
    // [63:60] - старшая цифра
    // [3:0]   - младшая цифра
    input logic [63:0] in_digits,
    input logic        in_overflow,

    // Выходное число: 16 шестнадцатеричных цифр
    output logic [63:0] out_hex,
    output logic        out_overflow,

    // Импульс готовности
    output logic done
);

  // ---------------------------------------------------------------
  // Определение основания входной системы счисления
  // ---------------------------------------------------------------
  function automatic int unsigned base_value(input logic [1:0] b);
    case (b)
      2'b00:   return 2;
      2'b01:   return 8;
      2'b10:   return 10;
      default: return 10;
    endcase
  endfunction


  // ---------------------------------------------------------------
  // Преобразование 16 цифр в 64-битное число
  // ---------------------------------------------------------------
  function automatic logic [63:0] convert_to_hex(input logic [63:0] digits,
                                                 input logic [1:0] in_sel);

    int unsigned ib;
    logic [63:0] value;
    logic [3:0] digit;
    integer i;

    begin
      ib = base_value(in_sel);
      value = 64'd0;

      // Последовательно обрабатываем цифры
      // от старшей к младшей.
      for (i = 15; i >= 0; i = i - 1) begin

        digit = digits[i*4+:4];

        // value = value * основание + текущая цифра
        value = value * ib + {60'b0, digit};

      end

      // Полученное число уже представлено
      // в двоичном виде, поэтому его 16
      // шестнадцатеричных цифр соответствуют
      // всем 64 битам результата.
      return value;
    end

  endfunction


  // ---------------------------------------------------------------
  // Комбинационная часть
  // ---------------------------------------------------------------
  logic [63:0] converted_value;

  always_comb begin
    converted_value = convert_to_hex(in_digits, input_base);
  end


  // ---------------------------------------------------------------
  // Регистры результата и управление запуском
  // ---------------------------------------------------------------
  logic        run_d;

  logic [63:0] result_reg;
  logic        overflow_reg;
  logic        done_reg;


  always_ff @(posedge clk) begin

    if (rst) begin

      run_d        <= 1'b0;
      result_reg   <= 64'd0;
      overflow_reg <= 1'b0;
      done_reg     <= 1'b0;

    end else begin

      run_d <= run;
      done_reg <= 1'b0;

      // Запуск только по фронту RUN
      if (run && !run_d) begin

        result_reg   <= converted_value;
        overflow_reg <= in_overflow;
        done_reg     <= 1'b1;

      end

    end

  end


  // ---------------------------------------------------------------
  // Выходы
  // ---------------------------------------------------------------
  assign out_hex      = result_reg;
  assign out_overflow = overflow_reg;
  assign done         = done_reg;

endmodule
