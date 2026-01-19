// ============================================================
// 文件名: div_unsigned.v
// 功能: 32位无符号整数除法器 (移位减法实现)
// ============================================================
module div_unsigned (
    input             clk,
    input             rst_n,
    input             start,          // 启动信号
    input      [31:0] dividend,       // 被除数
    input      [19:0] divisor,        // 除数
    output reg [31:0] quotient,       // 商
    output reg        done            // 完成信号
);

    // 状态定义
    localparam S_IDLE = 2'b00;
    localparam S_CALC = 2'b01;
    localparam S_DONE = 2'b10;

    reg [1:0]  state;
    reg [5:0]  count;
    reg [31:0] temp_a; 
    reg [31:0] temp_p;
    reg [19:0] temp_b;

    // 定义中间变量，用于组合逻辑计算
    reg [31:0] v_a;
    reg [31:0] v_p;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            quotient <= 0;
            done     <= 0;
            count    <= 0;
            temp_a   <= 0;
            temp_p   <= 0;
            temp_b   <= 0;
        end else begin
            case (state)
                S_IDLE: begin
                    done <= 0;
                    if (start) begin
                        state  <= S_CALC;
                        temp_a <= dividend;
                        temp_b <= divisor;
                        temp_p <= 0;
                        count  <= 0;
                    end
                end

                S_CALC: begin
                    if (count < 32) begin
                        // 1. 将当前寄存器值读入中间变量
                        v_p = temp_p;
                        v_a = temp_a;

                        // 2. 核心算法：移位 (使用中间变量计算)
                        v_p = {v_p[30:0], v_a[31]};
                        v_a = {v_a[30:0], 1'b0};

                        // 3. 核心算法：试减 (使用中间变量计算)
                        if (v_p >= temp_b) begin
                            v_p = v_p - temp_b;
                            v_a[0] = 1'b1; // 上商1
                        end

                        // 4. 将计算结果统一用 <= 存回寄存器
                        temp_p <= v_p;
                        temp_a <= v_a;
                        count  <= count + 1;
                    end else begin
                        state <= S_DONE;
                    end
                end

                S_DONE: begin
                    quotient <= temp_a; 
                    done     <= 1;
                    state    <= S_IDLE;
                end
                
                default: state <= S_IDLE;
            endcase
        end
    end

endmodule