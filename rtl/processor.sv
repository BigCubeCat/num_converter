module processor (
    input logic clk,
    input logic rst,
    /*! Импульс запуска: вычисление выполняется по фронту 0->1 */
    input logic run,
    /*! Основание входной системы счисления (см. abstract_number.sv) */
    input logic [1:0] input_base,
    /*! Основание выходной системы счисления */
    input logic [1:0] output_base,

    // Входное число (формат abstract_number)
    input logic [3:0] in_ones,
    input logic [3:0] in_tens,
    input logic [3:0] in_hundreds,
    input logic [3:0] in_thousands,
    input logic       in_overflow,

    // Выходное число (формат abstract_number)
    output logic [3:0] out_ones,
    output logic [3:0] out_tens,
    output logic [3:0] out_hundreds,
    output logic [3:0] out_thousands,
    output logic       out_overflow,

    /*! Импульс готовности: 1 такт после вычисления */
    output logic done
);

  // ---------------------------------------------------------------
  // Основание по коду
  // ---------------------------------------------------------------
  function automatic int unsigned base_value(input logic [1:0] b);
    case (b)
      2'b00:   return 2;
      2'b01:   return 8;
      2'b10:   return 10;
      2'b11:   return 16;
      default: return 10;
    endcase
  endfunction

  // ---------------------------------------------------------------
  // Комбинационная перекодировка
  // ---------------------------------------------------------------
  function automatic void convert(input logic [1:0] in_sel, input logic [1:0] out_sel,
                                  input logic [3:0] i_ones, i_tens, i_hundreds, i_thousands,
                                  input logic i_overflow, output logic [3:0] o_ones, o_tens,
                                  o_hundreds, o_thousands, output logic o_overflow);
    int unsigned ib, ob, v;
    logic [31:0] digit;

    ib = base_value(in_sel);
    ob = base_value(out_sel);

    // Разбор входного числа (позиционная запись).
    // Явное расширение до 32 бит исключает WIDTHEXPAND.
    v = {28'b0, i_thousands};
    v = v * ib + {28'b0, i_hundreds};
    v = v * ib + {28'b0, i_tens};
    v = v * ib + {28'b0, i_ones};

    // Формирование выходного числа.
    // Сначала сохраняем результат операции в 32-битную переменную,
    // затем явно выбираем младшие 4 бита цифры.
    digit = v % ob;
    o_ones = digit[3:0];

    digit = (v / ob) % ob;
    o_tens = digit[3:0];

    digit = (v / (ob * ob)) % ob;
    o_hundreds = digit[3:0];

    digit = (v / (ob * ob * ob)) % ob;
    o_thousands = digit[3:0];

    o_overflow = ((v / (ob * ob * ob * ob)) != 0) || i_overflow;
  endfunction

  logic [3:0] c_ones, c_tens, c_hundreds, c_thousands;
  logic c_overflow;

  always_comb begin
    convert(input_base, output_base, in_ones, in_tens, in_hundreds, in_thousands, in_overflow,
            c_ones, c_tens, c_hundreds, c_thousands, c_overflow);
  end

  // ---------------------------------------------------------------
  // Регистры результата, детектор фронта RUN, формирование done
  // ---------------------------------------------------------------
  logic run_d;
  logic [3:0] r_ones, r_tens, r_hundreds, r_thousands;
  logic r_overflow;
  logic done_r;

  always_ff @(posedge clk) begin
    if (rst) begin
      run_d       <= 1'b0;
      r_ones      <= 4'b0;
      r_tens      <= 4'b0;
      r_hundreds  <= 4'b0;
      r_thousands <= 4'b0;
      r_overflow  <= 1'b0;
      done_r      <= 1'b0;
    end else begin
      run_d  <= run;
      done_r <= 1'b0;
      // Запуск по фронту RUN (только один раз за импульс)
      if (run && !run_d) begin
        r_ones      <= c_ones;
        r_tens      <= c_tens;
        r_hundreds  <= c_hundreds;
        r_thousands <= c_thousands;
        r_overflow  <= c_overflow;
        done_r      <= 1'b1;
      end
    end
  end

  assign out_ones      = r_ones;
  assign out_tens      = r_tens;
  assign out_hundreds  = r_hundreds;
  assign out_thousands = r_thousands;
  assign out_overflow  = r_overflow;
  assign done          = done_r;

endmodule
