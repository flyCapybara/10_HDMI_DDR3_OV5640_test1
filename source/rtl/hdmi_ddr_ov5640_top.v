`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:Meyesemi 
// Engineer: Will
// 
// Create Date: 2023-03-17  
// Design Name:  
// Module Name: 
// Project Name: 
// Target Devices: Pango
// Tool Versions: 
// Description: 
//      
// Dependencies: 
// 
// Revision:
// Revision 1.0 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
`define UD #1
//cmos1、cmos2二选一，作为视频源输入
`define CMOS_1      //cmos1作为视频输入；
`define CMOS_2      //cmos2作为视频输入；

module hdmi_ddr_ov5640_top#(
	parameter MEM_ROW_ADDR_WIDTH   = 15         ,
	parameter MEM_COL_ADDR_WIDTH   = 10         ,
	parameter MEM_BADDR_WIDTH      = 3          ,
	parameter MEM_DQ_WIDTH         =  32        ,
	parameter MEM_DQS_WIDTH        =  32/8
)(
	input                                sys_clk              ,//50Mhz
    input                                sys_key              ,//加入按键输入
//OV5647
    output  [1:0]                        cmos_init_done       ,//OV5640寄存器初始化完成
    //coms1	
    inout                                cmos1_scl            ,//cmos1 i2c 
    inout                                cmos1_sda            ,//cmos1 i2c 
    input                                cmos1_vsync          ,//cmos1 vsync
    input                                cmos1_href           ,//cmos1 hsync refrence,data valid
    input                                cmos1_pclk           ,//cmos1 pxiel clock
    input   [7:0]                        cmos1_data           ,//cmos1 data
    output                               cmos1_reset          ,//cmos1 reset
    //coms2
    inout                                cmos2_scl            ,//cmos2 i2c 
    inout                                cmos2_sda            ,//cmos2 i2c 
    input                                cmos2_vsync          ,//cmos2 vsync
    input                                cmos2_href           ,//cmos2 hsync refrence,data valid
    input                                cmos2_pclk           ,//cmos2 pxiel clock
    input   [7:0]                        cmos2_data           ,//cmos2 data
    output                               cmos2_reset          ,//cmos2 reset
//DDR
    output                               mem_rst_n                 ,
    output                               mem_ck                    ,
    output                               mem_ck_n                  ,
    output                               mem_cke                   ,
    output                               mem_cs_n                  ,
    output                               mem_ras_n                 ,
    output                               mem_cas_n                 ,
    output                               mem_we_n                  ,
    output                               mem_odt                   ,
    output      [MEM_ROW_ADDR_WIDTH-1:0] mem_a                     ,
    output      [MEM_BADDR_WIDTH-1:0]    mem_ba                    ,
    inout       [MEM_DQ_WIDTH/8-1:0]     mem_dqs                   ,
    inout       [MEM_DQ_WIDTH/8-1:0]     mem_dqs_n                 ,
    inout       [MEM_DQ_WIDTH-1:0]       mem_dq                    ,
    output      [MEM_DQ_WIDTH/8-1:0]     mem_dm                    ,
    output reg                           heart_beat_led            ,
    output                               ddr_init_done             ,
//MS72xx       
    output                               rstn_out                  ,
    output                               iic_tx_scl                ,
    inout                                iic_tx_sda                ,
    output                               hdmi_int_led              ,//HDMI_OUT初始化完成
//HDMI_OUT
    output                               pix_clk                   ,//pixclk                           
    output     reg                       vs_out                    , 
    output     reg                       hs_out                    , 
    output     reg                       de_out                    ,
    output     reg[7:0]                  r_out                     , 
    output     reg[7:0]                  g_out                     , 
    output     reg[7:0]                  b_out         
);
/////////////////////////////////////////////////////////////////////////////////////
// ENABLE_DDR
    parameter CTRL_ADDR_WIDTH = MEM_ROW_ADDR_WIDTH + MEM_BADDR_WIDTH + MEM_COL_ADDR_WIDTH;//28
    parameter TH_1S = 27'd33000000;
/////////////////////////////////////////////////////////////////////////////////////
    reg  [15:0]                 rstn_1ms            ;
    wire                        cmos_scl            ;//cmos i2c clock
    wire                        cmos_sda            ;//cmos i2c data
    wire                        cmos_vsync          ;//cmos vsync
    wire                        cmos_href           ;//cmos hsync refrence,data valid
    wire                        cmos_pclk           ;//cmos pxiel clock
    wire   [7:0]                cmos_data           ;//cmos data
    wire                        cmos_reset          ;//cmos reset
    wire                        initial_en          ;
    wire[15:0]                  cmos1_d_16bit       ;
    wire                        cmos1_href_16bit    ;
    reg [7:0]                   cmos1_d_d0          ;
    reg                         cmos1_href_d0       ;
    reg                         cmos1_vsync_d0      ;
    wire                        cmos1_pclk_16bit    ;
    wire[15:0]                  cmos2_d_16bit       /*synthesis PAP_MARK_DEBUG="1"*/;
    wire                        cmos2_href_16bit    /*synthesis PAP_MARK_DEBUG="1"*/;
    reg [7:0]                   cmos2_d_d0          /*synthesis PAP_MARK_DEBUG="1"*/;
    reg                         cmos2_href_d0       /*synthesis PAP_MARK_DEBUG="1"*/;
    reg                         cmos2_vsync_d0      /*synthesis PAP_MARK_DEBUG="1"*/;
    wire                        cmos2_pclk_16bit    /*synthesis PAP_MARK_DEBUG="1"*/;
    wire[15:0]                  o_rgb565            ;
    wire                        pclk_in_test        ;    
    wire                        vs_in_test          ;
    wire                        de_in_test          ;
    wire[15:0]                  i_rgb565            ;
    wire                        de_re               ;
//axi bus   
    wire [CTRL_ADDR_WIDTH-1:0]  axi_awaddr                 ;
    wire                        axi_awuser_ap              ;
    wire [3:0]                  axi_awuser_id              ;
    wire [3:0]                  axi_awlen                  ;
    wire                        axi_awready                ;/*synthesis PAP_MARK_DEBUG="1"*/
    wire                        axi_awvalid                ;/*synthesis PAP_MARK_DEBUG="1"*/
    wire [MEM_DQ_WIDTH*8-1:0]   axi_wdata                  ;
    wire [MEM_DQ_WIDTH*8/8-1:0] axi_wstrb                  ;
    wire                        axi_wready                 ;/*synthesis PAP_MARK_DEBUG="1"*/
    wire [3:0]                  axi_wusero_id              ;
    wire                        axi_wusero_last            ;
    wire [CTRL_ADDR_WIDTH-1:0]  axi_araddr                 ;
    wire                        axi_aruser_ap              ;
    wire [3:0]                  axi_aruser_id              ;
    wire [3:0]                  axi_arlen                  ;
    wire                        axi_arready                ;/*synthesis PAP_MARK_DEBUG="1"*/
    wire                        axi_arvalid                ;/*synthesis PAP_MARK_DEBUG="1"*/
    wire [MEM_DQ_WIDTH*8-1:0]   axi_rdata                   /* synthesis syn_keep = 1 */;
    wire                        axi_rvalid                  /* synthesis syn_keep = 1 */;
    wire [3:0]                  axi_rid                    ;
    wire                        axi_rlast                  ;
    reg  [26:0]                 cnt                        ;
    reg  [15:0]                 cnt_1                      ;
//按键消抖和切换信号
    wire                        key_flag                   ;//按键标志
    wire                        key_state                  ;//按键状态   
    reg                         cam_selet                  ;//0: cmos1; 1: cmos2
/////////////////////////////////////////////////////////////////////////////////////
//PLL
    pll u_pll (
        .clkin1   (  sys_clk    ),//50MHz
        .clkout0  (  pix_clk    ),//37.125M 720P30
        .clkout1  (  cfg_clk    ),//10MHz
        .clkout2  (  clk_25M    ),//25M
        .pll_lock (  locked     )
    );

//配置7210
    ms72xx_ctl ms72xx_ctl(
        .clk             (  cfg_clk        ), //input       clk,
        .rst_n           (  rstn_out       ), //input       rstn,
        .init_over_tx    (  init_over_tx   ), //output      init_over,                                
        .init_over_rx    (  init_over_rx   ), //output      init_over,
        .iic_tx_scl      (  iic_tx_scl     ), //output      iic_scl,
        .iic_tx_sda      (  iic_tx_sda     ), //inout       iic_sda
        .iic_scl         (  iic_scl        ), //output      iic_scl,
        .iic_sda         (  iic_sda        )  //inout       iic_sda
    );
   assign    hdmi_int_led    =    init_over_tx; 
    
    always @(posedge cfg_clk)
    begin
    	if(!locked)
    	    rstn_1ms <= 16'd0;
    	else
    	begin
    		if(rstn_1ms == 16'h2710)
    		    rstn_1ms <= rstn_1ms;
    		else
    		    rstn_1ms <= rstn_1ms + 1'b1;
    	end
    end
    
    assign rstn_out = (rstn_1ms == 16'h2710);
//配置CMOS///////////////////////////////////////////////////////////////////////////////////
//OV5640 register configure enable    
    power_on_delay	power_on_delay_inst(
    	.clk_50M                 (sys_clk        ),//input
    	.reset_n                 (1'b1           ),//input	
    	.camera1_rstn            (cmos1_reset    ),//output
    	.camera2_rstn            (cmos2_reset    ),//output	
    	.camera_pwnd             (               ),//output
    	.initial_en              (initial_en     ) //output		
    );
//CMOS1 Camera 
    reg_config	coms1_reg_config(
    	.clk_25M                 (clk_25M            ),//input
    	.camera_rstn             (cmos1_reset        ),//input
    	.initial_en              (initial_en         ),//input		
    	.i2c_sclk                (cmos1_scl          ),//output
    	.i2c_sdat                (cmos1_sda          ),//inout
    	.reg_conf_done           (cmos_init_done[0]  ),//output config_finished
    	.reg_index               (                   ),//output reg [8:0]
    	.clock_20k               (                   ) //output reg
    );

//CMOS2 Camera 
    reg_config	coms2_reg_config(
    	.clk_25M                 (clk_25M            ),//input
    	.camera_rstn             (cmos2_reset        ),//input
    	.initial_en              (initial_en         ),//input		
    	.i2c_sclk                (cmos2_scl          ),//output
    	.i2c_sdat                (cmos2_sda          ),//inout
    	.reg_conf_done           (cmos_init_done[1]  ),//output config_finished
    	.reg_index               (                   ),//output reg [8:0]
    	.clock_20k               (                   ) //output reg
    );
//CMOS 8bit转16bit///////////////////////////////////////////////////////////////////////////////////
//CMOS1
    always@(posedge cmos1_pclk)
        begin
            cmos1_d_d0        <= cmos1_data    ;
            cmos1_href_d0     <= cmos1_href    ;
            cmos1_vsync_d0    <= cmos1_vsync   ;
        end

    cmos_8_16bit cmos1_8_16bit(
    	.pclk           (cmos1_pclk       ),//input
    	.rst_n          (cmos_init_done[0]),//input
    	.pdata_i        (cmos1_d_d0       ),//input[7:0]
    	.de_i           (cmos1_href_d0    ),//input
    	.vs_i           (cmos1_vsync_d0    ),//input
    	
    	.pixel_clk      (cmos1_pclk_16bit ),//output
    	.pdata_o        (cmos1_d_16bit    ),//output[15:0]
    	.de_o           (cmos1_href_16bit ) //output
    );
//CMOS2
    always@(posedge cmos2_pclk)
        begin
            cmos2_d_d0        <= cmos2_data    ;
            cmos2_href_d0     <= cmos2_href    ;
            cmos2_vsync_d0    <= cmos2_vsync   ;
        end

    cmos_8_16bit cmos2_8_16bit(
    	.pclk           (cmos2_pclk       ),//input
    	.rst_n          (cmos_init_done[1]),//input
    	.pdata_i        (cmos2_d_d0       ),//input[7:0]
    	.de_i           (cmos2_href_d0    ),//input
    	.vs_i           (cmos2_vsync_d0    ),//input
    	
    	.pixel_clk      (cmos2_pclk_16bit ),//output
    	.pdata_o        (cmos2_d_16bit    ),//output[15:0]
    	.de_o           (cmos2_href_16bit ) //output
    );
//输入视频源选择//////////////////////////////////////////////////////////////////////////////////////////
//==============================================================================
//  1. 新增：按键切换控制逻辑 (简单的计数器消抖)
//==============================================================================
reg [23:0]  key_cnt;        // 消抖计数器
reg         video_sel;      // 0: CMOS1, 1: CMOS2

always @(posedge sys_clk) begin
    // 假设 sys_key 按下为低电平(0)
    if (sys_key == 1'b0) begin
        if (key_cnt < 24'd10_000_000) // 约200ms消抖 (50MHz时钟)
            key_cnt <= key_cnt + 1'b1;
    end else begin
        key_cnt <= 24'd0;
    end

    // 计数满时翻转状态（只触发一次，利用计数器饱和特性）
    if (key_cnt == 24'd9_999_999) begin
        video_sel <= ~video_sel; 
    end
end

// Key2: A.2 模式切换 (需要消抖模块)
    wire key2_flag;
    reg  mode_a2_en; // 0: 普通显示, 1: 深度计算模式
    
    // 请确保你有 key_debounce.v 文件
    key_debounce u_key2 (
        .sys_clk(sys_clk), .sys_rst_n(rstn_out), .key_in(sys_key_mode), 
        .key_flag(key2_flag), .key_value()
    );

    always @(posedge sys_clk) begin
        if (!rstn_out) mode_a2_en <= 1'b0;
        else if (key2_flag) mode_a2_en <= ~mode_a2_en;
    end


//==============================================================================
//  2. 修改：视频源选择逻辑 (二选一 MUX)
//==============================================================================

// 预处理 CMOS1 的数据 (保留原代码中的位拼接逻辑，防止颜色错乱)
wire [15:0] cmos1_data_formatted;
assign cmos1_data_formatted = {cmos1_d_16bit[4:0], cmos1_d_16bit[10:5], cmos1_d_16bit[15:11]};

// 预处理 CMOS2 的数据
wire [15:0] cmos2_data_formatted;
assign cmos2_data_formatted = {cmos2_d_16bit[4:0], cmos2_d_16bit[10:5], cmos2_d_16bit[15:11]};

// 根据 video_sel 动态选择信号赋值给 _test 信号
// 这些 _test 信号会自动连接到下方的 fram_buf 模块，无需修改 fram_buf

assign pclk_in_test = (video_sel == 1'b0) ? cmos1_pclk_16bit     : cmos2_pclk_16bit;
assign vs_in_test   = (video_sel == 1'b0) ? cmos1_vsync_d0       : cmos2_vsync_d0;
assign de_in_test   = (video_sel == 1'b0) ? cmos1_href_16bit     : cmos2_href_16bit;
assign i_rgb565     = (video_sel == 1'b0) ? cmos1_data_formatted : cmos2_data_formatted;

//==============================================================================
//////////////////////////////////////////////////////////////////////////////////////////////////////////
//修改ddr读写模块v1
    fram_buf fram_buf(
        .ddr_clk        (  core_clk             ),//input                         ddr_clk,
        .ddr_rstn       (  ddr_init_done        ),//input                         ddr_rstn,
        //data_in                                  
        .vin_clk        (  pclk_in_test         ),//input                         vin_clk,
        .wr_fsync       (  vs_in_test           ),//input                         wr_fsync,
        .wr_en          (  de_in_test           ),//input                         wr_en,
        .wr_data        (  i_rgb565             ),//input  [15 : 0]  wr_data,
        //data_out
        .vout_clk       (  pix_clk              ),//input                         vout_clk,
        .rd_fsync       (  vs_o               ),//input                         rd_fsync,
        .rd_en          (  de_re                ),//input                         rd_en,
        .vout_de        (  de_o               ),//output                        vout_de,
        .vout_data      (  o_rgb565             ),//output [PIX_WIDTH- 1'b1 : 0]  vout_data,
        .init_done      (  init_done            ),//output reg                    init_done,
        //axi bus
        .axi_awaddr     (  axi_awaddr           ),// output[27:0]
        .axi_awid       (  axi_awuser_id        ),// output[3:0]
        .axi_awlen      (  axi_awlen            ),// output[3:0]
        .axi_awsize     (                       ),// output[2:0]
        .axi_awburst    (                       ),// output[1:0]
        .axi_awready    (  axi_awready          ),// input
        .axi_awvalid    (  axi_awvalid          ),// output               
        .axi_wdata      (  axi_wdata            ),// output[255:0]
        .axi_wstrb      (  axi_wstrb            ),// output[31:0]
        .axi_wlast      (  axi_wusero_last      ),// input
        .axi_wvalid     (                       ),// output
        .axi_wready     (  axi_wready           ),// input
        .axi_bid        (  4'd0                 ),// input[3:0]
        .axi_araddr     (  axi_araddr           ),// output[27:0]
        .axi_arid       (  axi_aruser_id        ),// output[3:0]
        .axi_arlen      (  axi_arlen            ),// output[3:0]
        .axi_arsize     (                       ),// output[2:0]
        .axi_arburst    (                       ),// output[1:0]
        .axi_arvalid    (  axi_arvalid          ),// output
        .axi_arready    (  axi_arready          ),// input
        .axi_rready     (                       ),// output
        .axi_rdata      (  axi_rdata            ),// input[255:0]
        .axi_rvalid     (  axi_rvalid           ),// input
        .axi_rlast      (  axi_rlast            ),// input
        .axi_rid        (  axi_rid              ) // input[3:0]         
    );

/////////////////////////////////////////////////////////////////////////////////////
//产生visa时序 
     sync_vg sync_vg(                            
        .clk            (  pix_clk              ),//input                   clk,                                 
        .rstn           (  init_done            ),//input                   rstn,                            
        .vs_out         (  vs_o                 ),//output reg              vs_out,                                                                                                                                      
        .hs_out         (  hs_o                 ),//output reg              hs_out,            
        .de_out         (                       ),//output reg              de_out, 
        .de_re          (  de_re                )    
    );  
////////////////////////////////////////////////////////////////////////////////////////////
//ddr    
        DDR3_50H u_DDR3_50H (
             .ref_clk                   (sys_clk            ),
             .resetn                    (rstn_out           ),// input
             .ddr_init_done             (ddr_init_done      ),// output
             .ddrphy_clkin              (core_clk           ),// output
             .pll_lock                  (pll_lock           ),// output

             .axi_awaddr                (axi_awaddr         ),// input [27:0]
             .axi_awuser_ap             (1'b0               ),// input
             .axi_awuser_id             (axi_awuser_id      ),// input [3:0]
             .axi_awlen                 (axi_awlen          ),// input [3:0]
             .axi_awready               (axi_awready        ),// output
             .axi_awvalid               (axi_awvalid        ),// input
             .axi_wdata                 (axi_wdata          ),
             .axi_wstrb                 (axi_wstrb          ),// input [31:0]
             .axi_wready                (axi_wready         ),// output
             .axi_wusero_id             (                   ),// output [3:0]
             .axi_wusero_last           (axi_wusero_last    ),// output
             .axi_araddr                (axi_araddr         ),// input [27:0]
             .axi_aruser_ap             (1'b0               ),// input
             .axi_aruser_id             (axi_aruser_id      ),// input [3:0]
             .axi_arlen                 (axi_arlen          ),// input [3:0]
             .axi_arready               (axi_arready        ),// output
             .axi_arvalid               (axi_arvalid        ),// input
             .axi_rdata                 (axi_rdata          ),// output [255:0]
             .axi_rid                   (axi_rid            ),// output [3:0]
             .axi_rlast                 (axi_rlast          ),// output
             .axi_rvalid                (axi_rvalid         ),// output

             .apb_clk                   (1'b0               ),// input
             .apb_rst_n                 (1'b1               ),// input
             .apb_sel                   (1'b0               ),// input
             .apb_enable                (1'b0               ),// input
             .apb_addr                  (8'b0               ),// input [7:0]
             .apb_write                 (1'b0               ),// input
             .apb_ready                 (                   ), // output
             .apb_wdata                 (16'b0              ),// input [15:0]
             .apb_rdata                 (                   ),// output [15:0]
             .apb_int                   (                   ),// output

             .mem_rst_n                 (mem_rst_n          ),// output
             .mem_ck                    (mem_ck             ),// output
             .mem_ck_n                  (mem_ck_n           ),// output
             .mem_cke                   (mem_cke            ),// output
             .mem_cs_n                  (mem_cs_n           ),// output
             .mem_ras_n                 (mem_ras_n          ),// output
             .mem_cas_n                 (mem_cas_n          ),// output
             .mem_we_n                  (mem_we_n           ),// output
             .mem_odt                   (mem_odt            ),// output
             .mem_a                     (mem_a              ),// output [14:0]
             .mem_ba                    (mem_ba             ),// output [2:0]
             .mem_dqs                   (mem_dqs            ),// inout [3:0]
             .mem_dqs_n                 (mem_dqs_n          ),// inout [3:0]
             .mem_dq                    (mem_dq             ),// inout [31:0]
             .mem_dm                    (mem_dm             ),// output [3:0]
             //debug
             .debug_data                (                   ),// output [135:0]
             .debug_slice_state         (                   ),// output [51:0]
             .debug_calib_ctrl          (                   ),// output [21:0]
             .ck_dly_set_bin            (                   ),// output [7:0]
             .force_ck_dly_en           (1'b0               ),// input
             .force_ck_dly_set_bin      (8'h05              ),// input [7:0]
             .dll_step                  (                   ),// output [7:0]
             .dll_lock                  (                   ),// output
             .init_read_clk_ctrl        (2'b0               ),// input [1:0]
             .init_slip_step            (4'b0               ),// input [3:0]
             .force_read_clk_ctrl       (1'b0               ),// input
             .ddrphy_gate_update_en     (1'b0               ),// input
             .update_com_val_err_flag   (                   ),// output [3:0]
             .rd_fake_stop              (1'b0               ) // input
       );
//----------------------------------------------------------------------
// 补全心跳信号逻辑
//----------------------------------------------------------------------
     always@(posedge core_clk) begin
        if (!ddr_init_done)
            cnt <= 27'd0;
        else if ( cnt >= TH_1S )
            cnt <= 27'd0;
        else
            cnt <= cnt + 27'd1;
     end

     always @(posedge core_clk) begin
        if (!ddr_init_done)
            heart_beat_led <= 1'd1;
        else if ( cnt >= TH_1S )
            heart_beat_led <= ~heart_beat_led; // 补上了这行翻转逻辑
     end

//==============================================================================
// 5. Task A.2 核心算法：多色竞争与深度计算
//==============================================================================
    
    // --- A. 定义追踪信号 ---
    wire [10:0] red_x_L, red_y_L, red_x_R;
    wire        red_det_L, red_det_R;
    wire [10:0] blue_x_L, blue_y_L, blue_x_R;
    wire        blue_det_L, blue_det_R;

    // --- B. 实例化追踪器 (并行运行) ---
    // !!! 关键修复：时钟必须使用对应的 cmos_pclk，否则无法采集数据 !!!
    
    // 1. 红色物体追踪 (R高, G低, B低)
    color_centroid_tracker u_track_red_L (
        .clk(cmos1_pclk), .rst_n(rstn_out), // <--- FIX: 使用 cmos1_pclk
        .vsync(cmos1_vsync_d0), .href(cmos1_href_d0), .pixel_data(cmos1_d_16bit),
        .r_min(5'd20), .r_max(5'd31), .g_min(6'd0), .g_max(6'd10), .b_min(5'd0), .b_max(5'd10), 
        .obj_center_x(red_x_L), .obj_center_y(red_y_L), .obj_detected(red_det_L)
    );
    color_centroid_tracker u_track_red_R (
        .clk(cmos2_pclk), .rst_n(rstn_out), // <--- FIX: 使用 cmos2_pclk
        .vsync(cmos2_vsync_d0), .href(cmos2_href_d0), .pixel_data(cmos2_d_16bit),
        .r_min(5'd20), .r_max(5'd31), .g_min(6'd0), .g_max(6'd10), .b_min(5'd0), .b_max(5'd10), 
        .obj_center_x(red_x_R), .obj_center_y(), .obj_detected(red_det_R) // 右眼Y坐标忽略
    );

    // 2. 蓝色物体追踪 (R低, G低, B高)
    color_centroid_tracker u_track_blue_L (
        .clk(cmos1_pclk), .rst_n(rstn_out), // <--- FIX: 使用 cmos1_pclk
        .vsync(cmos1_vsync_d0), .href(cmos1_href_d0), .pixel_data(cmos1_d_16bit),
        .r_min(5'd0), .r_max(5'd10), .g_min(6'd0), .g_max(6'd15), .b_min(5'd20), .b_max(5'd31), 
        .obj_center_x(blue_x_L), .obj_center_y(blue_y_L), .obj_detected(blue_det_L)
    );
    color_centroid_tracker u_track_blue_R (
        .clk(cmos2_pclk), .rst_n(rstn_out), // <--- FIX: 使用 cmos2_pclk
        .vsync(cmos2_vsync_d0), .href(cmos2_href_d0), .pixel_data(cmos2_d_16bit),
        .r_min(5'd0), .r_max(5'd10), .g_min(6'd0), .g_max(6'd15), .b_min(5'd20), .b_max(5'd31), 
        .obj_center_x(blue_x_R), .obj_center_y(), .obj_detected(blue_det_R) // 右眼Y坐标忽略
    );

    // --- C. 视差计算与仲裁 (Winner-Takes-All) ---
    reg [10:0] disp_red, disp_blue;
    reg [10:0] final_target_x, final_target_y;
    reg [10:0] final_target_disp;
    reg        final_target_valid;

    // 1. 边缘检测：将 CMOS1 VSYNC 同步到 sys_clk 域并检测上升沿
    reg vsync_r1, vsync_r2;
    always @(posedge sys_clk) begin
        vsync_r1 <= cmos1_vsync_d0;
        vsync_r2 <= vsync_r1;
    end
    wire vsync_pos = vsync_r1 && !vsync_r2; // VSYNC 上升沿脉冲

    // 2. 计算视差 (使用统一的 sys_clk，只有在 VSYNC 到来时才更新)
    always @(posedge sys_clk) begin
        if (vsync_pos) begin
            if (red_det_L && red_det_R && (red_x_L > red_x_R)) disp_red <= red_x_L - red_x_R;
            else disp_red <= 0;

            if (blue_det_L && blue_det_R && (blue_x_L > blue_x_R)) disp_blue <= blue_x_L - blue_x_R;
            else disp_blue <= 0;
        end
    end

    // 3. 仲裁逻辑：找出视差最大的（最近的）
    // 同样在 sys_clk 下运行，保证数据安全
    always @(posedge sys_clk) begin
        final_target_valid <= 0;
        final_target_disp  <= 0;
        
        if (disp_red > 0 && disp_blue > 0) begin
            final_target_valid <= 1;
            if (disp_red >= disp_blue) begin // 红色更近
                final_target_x <= red_x_L; final_target_y <= red_y_L; final_target_disp <= disp_red;
            end else begin                   // 蓝色更近
                final_target_x <= blue_x_L; final_target_y <= blue_y_L; final_target_disp <= disp_blue;
            end
        end 
        else if (disp_red > 0) begin // 只有红色
            final_target_valid <= 1;
            final_target_x <= red_x_L; final_target_y <= red_y_L; final_target_disp <= disp_red;
        end
        else if (disp_blue > 0) begin // 只有蓝色
            final_target_valid <= 1;
            final_target_x <= blue_x_L; final_target_y <= blue_y_L; final_target_disp <= disp_blue;
        end
    end

    // --- D. 深度与颜色转换 ---
    wire [15:0] w_depth_mm;
    wire [15:0] w_depth_color;
    wire [6:0]  w_dist_bar_len;

    // 使用简化版深度计算 (直接输入仲裁后的视差)
    // 假设你有 depth_calculate_simple 或 depth_calculate 模块
    depth_calculate_simple u_depth_calc_final (
        .sys_clk(sys_clk), .rst_n(rstn_out),
        .disparity(final_target_disp),
        .depth_mm(w_depth_mm),
        .depth_color(w_depth_color),
        .dist_bar_len(w_dist_bar_len)
    );

//==============================================================================
// 7. HDMI 输出处理 (画框与叠加逻辑)
//==============================================================================

    // A. 重建 LCD 坐标 (必须在 pix_clk 域)
    reg [11:0] lcd_x, lcd_y;
    always @(posedge pix_clk) begin
        if (!rstn_out) begin lcd_x <= 0; lcd_y <= 0; end
        else begin
            if (de_o) lcd_x <= lcd_x + 1; else lcd_x <= 0;
            if (vs_o) lcd_y <= 0; else if (de_o && lcd_x == 1279) lcd_y <= lcd_y + 1;
        end
    end

    // B. 定义画框区域
    parameter BOX_W = 12'd100;
    parameter BOX_H = 12'd100;
    parameter BAR_H = 12'd10;

    wire [11:0] tx = {1'b0, final_target_x}; // 目标 X
    wire [11:0] ty = {1'b0, final_target_y}; // 目标 Y

    // 计算距离
    wire [11:0] dx = (lcd_x > tx) ? (lcd_x - tx) : (tx - lcd_x);
    wire [11:0] dy = (lcd_y > ty) ? (lcd_y - ty) : (ty - lcd_y);

    // 边框判定
    wire is_box = (dx < (BOX_W >> 1)) && (dy < (BOX_H >> 1)) && ((dx > (BOX_W >> 1) - 3) || (dy > (BOX_H >> 1) - 3));
    
    // 能量条判定
    wire [11:0] bar_len = {5'd0, w_dist_bar_len}; // 0~100
    wire is_bar = (lcd_y < (ty - (BOX_H >> 1) - 5)) && 
                  (lcd_y > (ty - (BOX_H >> 1) - 5 - BAR_H)) &&
                  (dx < (BOX_W >> 1)) && (dx < bar_len);

    // C. 像素混合输出
    reg [15:0] final_pixel;
    
    always @(*) begin
        // 只有在 A.2 模式开启 且 有有效目标时才叠加
        if (mode_a2_en && final_target_valid) begin
            if (is_bar)      final_pixel = w_depth_color; // 距离条
            else if (is_box) final_pixel = w_depth_color; // 边框
            else             final_pixel = o_rgb565;      // 原图
        end else begin
            final_pixel = o_rgb565;
        end
    end

    // D. 最终输出寄存
    always@(posedge pix_clk) begin
        r_out <= {final_pixel[15:11], 3'b0};
        g_out <= {final_pixel[10:5],  2'b0};
        b_out <= {final_pixel[4:0],   3'b0}; 
        vs_out <= vs_o;
        hs_out <= hs_o;
        de_out <= de_o;
    end


endmodule
