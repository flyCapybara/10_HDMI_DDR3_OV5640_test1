module depth_calculate_simple (
    input             sys_clk,
    input             rst_n,
    input [10:0]      disparity,     // 输入视差 (最大 1280)
    
    output reg [15:0] depth_mm,      // 输出深度 (毫米)
    output reg [15:0] depth_color,   // 输出颜色
    output reg [6:0]  dist_bar_len   // 输出能量条长度
);

    // 参数：f * B (根据你的参数 1.45mm焦距, 30mm基线)
    parameter DEPTH_CONST = 32'd31071; 

    reg         div_start;
    wire        div_done;
    wire [31:0] div_res;
    reg [10:0]  disparity_d;

    // 检测视差变化，触发计算
    always @(posedge sys_clk) begin
        disparity_d <= disparity;
        div_start <= 0;
        
        // 当视差改变 且 大于2 (防止除0和噪点) 时启动
        if (disparity != disparity_d && disparity > 2) begin
            div_start <= 1;
        end
    end

    // ---------------------------------------------------------
    // 直接例化你提供的 div_unsigned
    // ---------------------------------------------------------
    div_unsigned u_depth_div (
        .clk      (sys_clk),
        .rst_n    (rst_n),
        .start    (div_start),
        .dividend (DEPTH_CONST),        // 常数 K (32位)
        .divisor  ({9'd0, disparity}),  // 关键：将11位视差补零扩展到20位！
        .quotient (div_res),            // 结果 Z
        .done     (div_done)
    );

    // 结果映射逻辑 (根据算出的 div_res 变色)
    always @(posedge sys_clk or negedge rst_n) begin
        if (!rst_n) begin
            depth_mm    <= 0;
            depth_color <= 16'hFFFF;
        end else if (div_done) begin
            depth_mm <= div_res[15:0];
            
            // 颜色映射 (近红远蓝)
            if (div_res < 300) begin
                depth_color <= 16'hF800; // 红
                dist_bar_len <= 100;
            end else if (div_res < 800) begin
                depth_color <= 16'h07E0; // 绿
                dist_bar_len <= 50;
            end else begin
                depth_color <= 16'h001F; // 蓝
                dist_bar_len <= 10;
            end
        end 
        else if (disparity <= 2) begin
            depth_color <= 16'hFFFF; // 无效数据为白色
            dist_bar_len <= 0;
        end
    end

endmodule