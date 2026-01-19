// ============================================================
// 文件名: color_centroid_tracker.v
// 功能: 通用颜色质心追踪模块 (计算 X 和 Y 坐标)
// 适用: 红色、蓝色、绿色等任意颜色物体追踪
// ============================================================
module color_centroid_tracker (
    input             clk,          // 像素时钟 (pix_clk)
    input             rst_n,        // 系统复位
    input             vsync,        // 场同步信号
    input             href,         // 行有效信号
    input [15:0]      pixel_data,   // RGB565 数据输入
    
    // --- 通用颜色阈值设置 (通过顶层实例化时指定) ---
    input [4:0]       r_min, input [4:0] r_max, // 红色范围
    input [5:0]       g_min, input [5:0] g_max, // 绿色范围
    input [4:0]       b_min, input [4:0] b_max, // 蓝色范围
    
    // --- 输出结果 ---
    output reg [10:0] obj_center_x, // 质心 X 坐标
    output reg [10:0] obj_center_y, // 质心 Y 坐标
    output reg        obj_detected  // 是否检测到物体
);

    // ============================================================
    // 1. 像素解包与二值化
    // ============================================================
    wire [4:0] r = pixel_data[15:11];
    wire [5:0] g = pixel_data[10:5];
    wire [4:0] b = pixel_data[4:0];

    // 判断当前像素是否在设定的颜色范围内
    wire is_target_color;
    assign is_target_color = (r >= r_min && r <= r_max) &&
                             (g >= g_min && g <= g_max) &&
                             (b >= b_min && b <= b_max);

    // ============================================================
    // 2. 坐标计数器 (生成当前的 x, y)
    // ============================================================
    reg [10:0] h_cnt; // 行内像素计数 (X)
    reg [10:0] v_cnt; // 行数计数 (Y)
    reg        href_d;

    // X 坐标计数
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) h_cnt <= 0;
        else if (href) h_cnt <= h_cnt + 1;
        else h_cnt <= 0;
    end

    // Y 坐标计数
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_cnt <= 0;
            href_d <= 0;
        end else begin
            href_d <= href;
            if (vsync) begin
                v_cnt <= 0; // 场同步清零
            end else if (href_d && !href) begin 
                v_cnt <= v_cnt + 1; // 行结束(下降沿)时，行号加1
            end
        end
    end

    // ============================================================
    // 3. 累加器 (Sum)
    // ============================================================
    reg [31:0] sum_x;
    reg [31:0] sum_y;
    reg [19:0] cnt_pixels; // 有效点数

    // ============================================================
    // 4. 除法器例化 (并行计算 X 和 Y)
    // ============================================================
    reg         div_start;
    wire        div_done_x, div_done_y;
    wire [31:0] res_x, res_y;

    // 例化除法器计算 X 质心: sum_x / cnt_pixels
    div_unsigned u_div_x (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (div_start),
        .dividend (sum_x),
        .divisor  (cnt_pixels),
        .quotient (res_x),
        .done     (div_done_x)
    );

    // 例化除法器计算 Y 质心: sum_y / cnt_pixels
    div_unsigned u_div_y (
        .clk      (clk),
        .rst_n    (rst_n),
        .start    (div_start),
        .dividend (sum_y),
        .divisor  (cnt_pixels),
        .quotient (res_y),
        .done     (div_done_y)
    );

    // ============================================================
    // 5. 主控制逻辑
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sum_x        <= 0;
            sum_y        <= 0;
            cnt_pixels   <= 0;
            obj_center_x <= 0;
            obj_center_y <= 0;
            obj_detected <= 0;
            div_start    <= 0;
        end else begin
            // 脉冲信号，默认拉低
            div_start <= 0;

            // --- Case 1: 帧结束 (VSYNC)，开始结算 ---
            if (vsync) begin
                // A. 触发计算
                // 如果点数足够多(>20)，且还没开始算，且除法器空闲，则启动
                if (cnt_pixels > 20 && div_start == 0 && !div_done_x) begin
                    div_start <= 1; 
                end
                // 如果点数太少，视为噪点
                else if (cnt_pixels <= 20) begin
                    obj_detected <= 0;
                    // 可选：obj_center_x <= 0; 防止乱飞
                end
                
                // B. 获取结果
                // 必须等待 X 和 Y 都计算完成
                if (div_done_x && div_done_y) begin
                    obj_center_x <= res_x[10:0];
                    obj_center_y <= res_y[10:0];
                    obj_detected <= 1;
                    
                    // 清空累加器，为下一帧做准备
                    sum_x <= 0;
                    sum_y <= 0;
                    cnt_pixels <= 0;
                end
            end 
            // --- Case 2: 扫描中 (HREF)，进行累加 ---
            else if (href && is_target_color) begin
                sum_x <= sum_x + h_cnt;     // 累加 X 坐标
                sum_y <= sum_y + v_cnt;     // 累加 Y 坐标
                cnt_pixels <= cnt_pixels + 1; // 累加点数
            end
        end
    end

endmodule