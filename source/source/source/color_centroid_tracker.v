// ============================================================
// 文件名: color_centroid_tracker.v
// 功能: 颜色质心追踪模块
// ============================================================
module color_centroid_tracker (
    input             clk,          // 像素时钟
    input             rst_n,
    input             vsync,        // 场同步
    input             href,         // 行有效
    input [15:0]      pixel_data,   // RGB565 数据
    
    // 颜色阈值设置
    input [4:0]       r_min,        // 红色分量下限
    input [5:0]       g_max,        // 绿色分量上限
    input [4:0]       b_max,        // 蓝色分量上限
    
    output reg [10:0] obj_center_x, // 计算出的物体 X 中心坐标
    output reg        obj_detected  // 当前帧是否检测到物体
);

    // RGB565 分解
    wire [4:0] r = pixel_data[15:11];
    wire [5:0] g = pixel_data[10:5];
    wire [4:0] b = pixel_data[4:0];

    // 1. 颜色二值化
    wire is_target_color;
    assign is_target_color = (r >= r_min) && (g <= g_max) && (b <= b_max);

    // 2. 坐标计数器
    reg [10:0] h_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) h_cnt <= 0;
        else if (href) h_cnt <= h_cnt + 1;
        else h_cnt <= 0;
    end

    // ============================================
    // 定义连接除法器的信号
    // ============================================
    reg         div_start;      // 控制信号
    wire        div_done;       // 完成信号
    wire [31:0] div_res;        // 结果信号
    
    // 累加器和计数器
    reg [31:0]  sum_x;          
    reg [19:0]  cnt_pixels;     

    // ============================================
    // 例化除法器
    // ============================================
    div_unsigned u_divider (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (div_start),
        .dividend (sum_x),
        .divisor  (cnt_pixels),
        .quotient (div_res),
        .done     (div_done)
    );

    // ============================================
    // 主逻辑控制
    // ============================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // 复位所有寄存器
            sum_x        <= 0;
            cnt_pixels   <= 0;
            obj_center_x <= 0;
            obj_detected <= 0;
            div_start    <= 0;
        end else begin
            
            // 默认把启动按钮松开 (产生脉冲的关键)
            div_start <= 0; 

            // --- 帧结束 (VSYNC) 时进行计算 ---
            if (vsync) begin
                // A. 如果点数够多，且还没开始算，就启动除法
                if (cnt_pixels > 20 && div_start == 0 && div_done == 0) begin
                    div_start <= 1; // 产生一个高电平脉冲
                end
                // 如果点数太少（噪点），视为未检测到
                else if (cnt_pixels <= 20) begin
                    obj_detected <= 0;
                    obj_center_x <= 0;
                end
                
                // B. 等待除法完成
                if (div_done) begin
                    obj_center_x <= div_res[10:0]; // 读取结果
                    obj_detected <= 1;
                    
                    // 算完后，清空累加器，准备下一帧
                    sum_x <= 0;
                    cnt_pixels <= 0;
                end
            end 
            // --- 扫描中 (HREF) 进行累加 ---
            else if (href && is_target_color) begin
                sum_x <= sum_x + h_cnt;
                cnt_pixels <= cnt_pixels + 1;
            end
        end
    end
endmodule
