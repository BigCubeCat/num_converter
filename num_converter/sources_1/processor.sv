module processor (
    input logic clk,
    input logic rst,

    // Импульс запуска по фронту 0 - 1
    input logic run,

    input logic [1:0] input_base,

    // Входное число
    // 16 цифр по 4 бита
    // [63:60] - старшая цифра
    // [3:0]   - младшая цифра
    input logic [63:0] in_digits,
    input logic        in_overflow,

    output logic [63:0] out_hex,
    output logic        out_overflow,

    output logic done
);

  function automatic int unsigned base_value(input logic [1:0] b);
    case (b)
      2'b00:   return 2;
      2'b01:   return 8;
      2'b10:   return 10;
      default: return 10;
    endcase
  endfunction


  function automatic logic [63:0] convert_to_hex(input logic [63:0] digits,
                                                 input logic [1:0] in_sel);

    int unsigned ib;
    logic [63:0] value;
    logic [3:0] digit;
    integer i;

    begin
      ib = base_value(in_sel);
      value = 64'd0;

      for (i = 15; i >= 0; i = i - 1)
      begin
        digit = digits[i*4+:4];
        value = value * ib + {60'b0, digit};
      end

      return value;
    end

  endfunction


  logic [63:0] converted_value;

  always_comb begin
    converted_value = convert_to_hex(in_digits, input_base);
  end


  logic        run_d;

  logic [63:0] result_reg;
  logic        overflow_reg;
  logic        done_reg;


  always_ff @(posedge clk)
  begin

    if (rst)
      begin
        run_d        <= 1'b0;
        result_reg   <= 64'd0;
        overflow_reg <= 1'b0;
        done_reg     <= 1'b0;
      end
    else
      begin
        run_d <= run;
        done_reg <= 1'b0;

        if (run && !run_d)
          begin
            result_reg   <= converted_value;
            overflow_reg <= in_overflow;
            done_reg     <= 1'b1;
          end
      end
  end


  assign out_hex      = result_reg;
  assign out_overflow = overflow_reg;
  assign done         = done_reg;

endmodule