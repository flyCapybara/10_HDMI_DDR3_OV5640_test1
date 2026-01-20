// 按键消抖模块
module key_debounce(
    input            sys_clk,
    input            sys_rst_n,
    input            key_in,
    output reg       key_flag,  // 按键有效脉冲
    output reg       key_value  // 消抖后的按键状态
);
    reg [31:0] delay_cnt;
    reg        key_reg;
    
    always @(posedge sys_clk or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            key_reg   <= 1'b1;
            delay_cnt <= 32'd0;
            key_flag  <= 1'b0;
            key_value <= 1'b1;
        end else begin
            key_reg <= key_in;
            if (key_reg != key_in) begin // 检测到抖动
                delay_cnt <= 32'd1000000; // 20ms @ 50MHz
            end else begin
                if (delay_cnt > 0)
                    delay_cnt <= delay_cnt - 1'b1;
                else begin
                    if (key_value != key_in) begin
                        key_value <= key_in;
                        if (key_in == 1'b0) // 按下触发
                            key_flag <= 1'b1;
                    end else begin
                        key_flag <= 1'b0;
                    end
                end
            end
        end
    end
endmodule