
module state_machine (
    input logic clk,
    input logic rst,

    // Интерфейс клавиатуры
    input logic       key_valid,
    input logic [3:0] key_code,

    // Результат для дисплея
    output logic [63:0] display_hex,
    output logic        display_valid,

    // Количество введенных цифр (для индикации и отладки)
    output logic [4:0] digits_entered
);

  // ---------------------------------------------------------------
  // Коды клавиш
  // ---------------------------------------------------------------

  localparam logic [3:0] KEY_A    = 4'hA;
  localparam logic [3:0] KEY_B    = 4'hB;
  localparam logic [3:0] KEY_C    = 4'hC;
  localparam logic [3:0] KEY_D    = 4'hD;
  localparam logic [3:0] KEY_HASH = 4'hF;


  // ---------------------------------------------------------------
  // Состояния конечного автомата
  // ---------------------------------------------------------------

  typedef enum logic [1:0] {
    WAIT_BASE,       // Ожидание выбора основания
    ENTER_DIGITS,    // Ввод цифр
    WAIT_PROCESSOR,  // Ожидание вычисления
    SHOW_RESULT      // Отображение результата
  } state_t;

  state_t        state;


  // ---------------------------------------------------------------
  // Внутренние регистры
  // ---------------------------------------------------------------

  // Основание входного числа:
  // 00 - 2
  // 01 - 8
  // 10 - 10
  logic   [ 1:0] input_base_reg;

  // Вводимое число (16 цифр по 4 бита)
  logic   [63:0] input_digits_reg;

  // Количество введенных цифр
  // 5 бит позволяют хранить значения от 0 до 31
  logic   [ 4:0] digit_count;


  // ---------------------------------------------------------------
  // Интерфейс процессора
  // ---------------------------------------------------------------

  logic          proc_run;
  logic   [63:0] proc_result;
  logic          proc_overflow;
  logic          proc_done;

  // Сброс процессора также выполняется при нажатии #
  logic          proc_rst;

  assign proc_rst = rst || (key_valid && key_code == KEY_HASH);


  // ---------------------------------------------------------------
  // Подключение процессора
  // ---------------------------------------------------------------

  processor u_processor (
      .clk(clk),
      .rst(proc_rst),

      .run       (proc_run),
      .input_base(input_base_reg),

      .in_digits  (input_digits_reg),
      .in_overflow(1'b0),

      .out_hex     (proc_result),
      .out_overflow(proc_overflow),
      .done        (proc_done)
  );


  // ---------------------------------------------------------------
  // Конечный автомат
  // ---------------------------------------------------------------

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

      // RUN должен быть импульсом длительностью один такт
      proc_run <= 1'b0;


      // -------------------------------------------------------
      // Глобальный сброс по кнопке #
      // -------------------------------------------------------

      if (key_valid && key_code == KEY_HASH) begin

        state            <= WAIT_BASE;

        input_base_reg   <= 2'b00;
        input_digits_reg <= 64'd0;
        digit_count      <= 5'd0;

        display_hex      <= 64'd0;
        display_valid    <= 1'b0;

      end else begin

        case (state)


          // ------------------------------------------------
          // Ожидание выбора основания
          // ------------------------------------------------

          WAIT_BASE: begin

            if (key_valid) begin

              case (key_code)

                KEY_A: begin
                  // Двоичная система
                  input_base_reg <= 2'b00;

                  input_digits_reg <= 64'd0;
                  digit_count <= 5'd0;

                  state <= ENTER_DIGITS;
                end

                KEY_B: begin
                  // Восьмеричная система
                  input_base_reg <= 2'b01;

                  input_digits_reg <= 64'd0;
                  digit_count <= 5'd0;

                  state <= ENTER_DIGITS;
                end

                KEY_C: begin
                  // Десятичная система
                  input_base_reg <= 2'b10;

                  input_digits_reg <= 64'd0;
                  digit_count <= 5'd0;

                  state <= ENTER_DIGITS;
                end

                default: begin
                  // Остальные кнопки игнорируются
                end

              endcase

            end

          end


          // ------------------------------------------------
          // Ввод цифр
          // ------------------------------------------------

          ENTER_DIGITS: begin

            if (key_valid) begin

              // ---------------------------------------
              // Обработка цифровых клавиш 0-9
              // ---------------------------------------

              if (key_code <= 4'd9) begin

                // Проверяем допустимость цифры
                // для выбранного основания

                if (
                                    (input_base_reg == 2'b00 && key_code <= 4'd1) ||
                                    (input_base_reg == 2'b01 && key_code <= 4'd7) ||
                                    (input_base_reg == 2'b10 && key_code <= 4'd9)
                                ) begin

                  // Сдвигаем введенные цифры влево
                  // и добавляем новую цифру справа.
                  //
                  // Например:
                  // 1 -> 0x1
                  // 2 -> 0x12
                  // 3 -> 0x123

                  input_digits_reg <= {input_digits_reg[59:0], key_code};

                  // Проверяем достижение лимита
                  if (digit_count == 5'd15) begin

                    digit_count <= 5'd16;

                    // Запускаем процессор
                    proc_run <= 1'b1;

                    state <= WAIT_PROCESSOR;

                  end else begin

                    digit_count <= digit_count + 1'b1;

                  end

                end

              end  // ---------------------------------------
                   // Кнопка D: завершение ввода
                   // ---------------------------------------

              else if (key_code == KEY_D) begin

                // Нельзя завершить пустой ввод
                if (digit_count != 5'd0) begin

                  proc_run <= 1'b1;

                  state <= WAIT_PROCESSOR;

                end

              end

              // Все остальные символы игнорируются

            end

          end


          // ------------------------------------------------
          // Ожидание завершения вычисления
          // ------------------------------------------------

          WAIT_PROCESSOR: begin

            if (proc_done) begin

              // Сохраняем результат процессора
              display_hex <= proc_result;

              display_valid <= 1'b1;

              state <= SHOW_RESULT;

            end

          end


          // ------------------------------------------------
          // Отображение результата
          // ------------------------------------------------

          SHOW_RESULT: begin

            // Любая кнопка возвращает автомат
            // в начальное состояние.
            // Кнопка # также обрабатывается
            // глобальным сбросом выше.

            if (key_valid) begin

              state <= WAIT_BASE;

              input_base_reg <= 2'b00;
              input_digits_reg <= 64'd0;
              digit_count <= 5'd0;

              display_hex <= 64'd0;
              display_valid <= 1'b0;

            end

          end


          // ------------------------------------------------
          // Защита от неизвестного состояния
          // ------------------------------------------------

          default: begin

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


  // ---------------------------------------------------------------
  // Выход количества введенных цифр
  // ---------------------------------------------------------------

  assign digits_entered = digit_count;

endmodule
