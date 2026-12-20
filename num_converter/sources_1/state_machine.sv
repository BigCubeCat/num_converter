
module state_machine (
    input logic clk,
    input logic rst,

    input logic       key_valid,
    input logic [3:0] key_code,

    output logic [63:0] display_hex,
    output logic        display_valid,

    output logic [4:0] digits_entered
);

  localparam logic [3:0] KEY_A    = 4'hA;
  localparam logic [3:0] KEY_B    = 4'hB;
  localparam logic [3:0] KEY_C    = 4'hC;
  localparam logic [3:0] KEY_D    = 4'hD;
  localparam logic [3:0] KEY_HASH = 4'hF; // #

  typedef enum logic [1:0] {
    WAIT_BASE,
    ENTER_DIGITS,
    WAIT_PROCESSOR,
    SHOW_RESULT
  } state_t;

  state_t        state;


  // Внутренние регистры

  logic   [ 1:0] input_base_reg;

  // Вводимое число (16 цифр по 4 бита)
  logic   [63:0] input_digits_reg;

  // Количество введенных цифр
  // 5 бит позволяют хранить значения от 0 до 31
  logic   [ 4:0] digit_count;


  logic          proc_run;
  logic   [63:0] proc_result;
  logic          proc_overflow;
  logic          proc_done;

  logic          proc_rst;

  assign proc_rst = rst || (key_valid && key_code == KEY_HASH);


  processor u_processor (
      .clk(clk),
      .rst(proc_rst),

      .run(proc_run),
      .input_base(input_base_reg),

      .in_digits(input_digits_reg),
      .in_overflow(1'b0),

      .out_hex(proc_result),
      .out_overflow(proc_overflow),
      .done(proc_done)
  );


  always_ff @(posedge clk) begin

    if (rst) begin

      state            <= WAIT_BASE;

      input_base_reg   <= 2'b00;
      input_digits_reg <= 64'd0;
      digit_count      <= 5'd0;

      proc_run         <= 1'b0;

      display_hex      <= 64'd0;
      display_valid    <= 1'b0;

    end else begin

      proc_run <= 1'b0;

      if (key_valid && key_code == KEY_HASH)
      begin

        state            <= WAIT_BASE;

        input_base_reg   <= 2'b00;
        input_digits_reg <= 64'd0;
        digit_count      <= 5'd0;

        display_hex      <= 64'd0;
        display_valid    <= 1'b0;

      end else begin

        case (state)

          WAIT_BASE:
          begin
            display_hex   <= 64'd0;
            display_valid <= 1'b0;

            if (key_valid)
            begin

              case (key_code)
                KEY_A:
                  begin
                    // Двоичная система
                    input_base_reg <= 2'b00;

                    input_digits_reg <= 64'd0;
                    digit_count <= 5'd0;

                    state <= ENTER_DIGITS;
                  end

                KEY_B:
                  begin
                    // Восьмеричная система
                    input_base_reg <= 2'b01;

                    input_digits_reg <= 64'd0;
                    digit_count <= 5'd0;

                    state <= ENTER_DIGITS;
                  end

                KEY_C:
                  begin
                    // Десятичная система
                    input_base_reg <= 2'b10;

                    input_digits_reg <= 64'd0;
                    digit_count <= 5'd0;

                    state <= ENTER_DIGITS;
                  end

                default:
                  begin
                    // Остальные кнопки игнорируются
                  end
              endcase
            end
          end


          ENTER_DIGITS: begin
            display_hex   <= input_digits_reg;
            display_valid <= (digit_count != 5'd0);

            if (key_valid) begin

              // Обработка цифровых клавиш 0-9

              if (key_code <= 4'd9) begin

                if (
                    (input_base_reg == 2'b00 && key_code <= 4'd1) ||
                    (input_base_reg == 2'b01 && key_code <= 4'd7) ||
                    (input_base_reg == 2'b10 && key_code <= 4'd9)
                )
                  begin

                    input_digits_reg <= {input_digits_reg[59:0], key_code};

                    if (digit_count == 5'd15)
                      begin
                        digit_count <= 5'd16;
                        display_hex <= {input_digits_reg[59:0], key_code};
                        proc_run <= 1'b1;
                        state <= WAIT_PROCESSOR;
                      end
                  else
                    begin

                      digit_count <= digit_count + 1'b1;
                    end
                end
              end 
                   // D

              else if (key_code == KEY_D)
              begin

                // Нельзя завершить пустой ввод
                if (digit_count != 5'd0)
                begin
                  proc_run <= 1'b1;
                  state <= WAIT_PROCESSOR;
                end

              end

              // Все остальные символы игнорируем
            end
          end

          WAIT_PROCESSOR:
            begin

              if (proc_done)
              begin
                display_hex <= proc_result;
                display_valid <= 1'b1;
                state <= SHOW_RESULT;
              end
            end

          

          SHOW_RESULT:
          begin
            if (key_valid)
              begin

                state <= WAIT_BASE;

                input_base_reg <= 2'b00;
                input_digits_reg <= 64'd0;
                digit_count <= 5'd0;

                display_hex <= 64'd0;
                display_valid <= 1'b0;

              end

          end


          // unknown state
          default:
            begin

              state <= WAIT_BASE;

              input_base_reg <= 2'b00;
              input_digits_reg <= 64'd0;
              digit_count <= 5'd0;

              display_hex <= 64'd0;
              display_valid <= 1'b0;
            end
        endcase
      end
    end
  end


  assign digits_entered = digit_count;

endmodule