// PCIe Gen 4 x4 Integrated Controller
// Top-level module with PHY, DLL, and TL integration
// Author: Duchuy1702
// Date: 2026-05-27

module pcie_gen4_controller (
    input clk,                          // 250 MHz reference clock
    input rst_n,                        // Active-low reset
    
    // PHY TX Interface (4 lanes)
    output [7:0] tx_data_lane [0:3],    // TX data per lane
    output [3:0] tx_valid,              // TX valid per lane
    output [3:0] tx_k,                  // K character indicator
    
    // PHY RX Interface (4 lanes)
    input [7:0] rx_data_lane [0:3],     // RX data per lane
    input [3:0] rx_valid,               // RX valid per lane
    input [3:0] rx_k,                   // K character indicator
    
    // User TX TLP Interface
    input tx_tlp_valid,
    output tx_tlp_ready,
    input [127:0] tx_tlp_data,
    
    // User RX TLP Interface
    output rx_tlp_valid,
    input rx_tlp_ready,
    output [127:0] rx_tlp_data,
    
    // Status Signals
    output link_up,
    output [1:0] link_speed,            // 0=Gen1, 1=Gen2, 2=Gen3, 3=Gen4
    output [3:0] lanes_active,
    output [3:0] ltssm_state            // LTSSM current state
);

// ============================================
// PARAMETERS & LOCALPARAMS
// ============================================
parameter GEN = 4;                      // PCIe Generation
parameter LANES = 4;                    // Number of lanes
parameter DATA_WIDTH = 128;             // User data width
parameter SPEED_GEN4 = 16;              // 16 GT/s for Gen 4

// LTSSM States
localparam LTSSM_DETECT = 4'h0;
localparam LTSSM_POLLING = 4'h1;
localparam LTSSM_CONFIG = 4'h2;
localparam LTSSM_L0 = 4'h3;
localparam LTSSM_RECOVERY = 4'h4;
localparam LTSSM_DISABLED = 4'h5;

// ============================================
// INTERNAL SIGNALS
// ============================================
reg [3:0] ltssm_current_state, ltssm_next_state;
reg [3:0] lanes_active_reg;
reg [1:0] link_speed_reg;
reg link_up_reg;

// PHY signals
wire [7:0] phy_tx_data [0:3];
wire [3:0] phy_tx_valid;
wire [3:0] phy_tx_k;
wire [7:0] phy_rx_data [0:3];
wire [3:0] phy_rx_valid;
wire [3:0] phy_rx_k;

// DLL signals
wire [7:0] dll_tx_data [0:3];
wire [3:0] dll_tx_valid;
wire [7:0] dll_rx_data [0:3];
wire [3:0] dll_rx_valid;

// TL signals
wire tl_tx_valid;
wire tl_rx_valid;

// Lane alignment
reg [3:0] lane_aligned;
reg [3:0] comma_detect;

// ============================================
// PHY LAYER INSTANCE
// ============================================
pcie_phy_layer #(
    .LANES(LANES)
) phy_inst (
    .clk(clk),
    .rst_n(rst_n),
    
    // TX Interface
    .tx_data_in(phy_tx_data),
    .tx_valid_in(phy_tx_valid),
    .tx_k_in(phy_tx_k),
    
    .tx_data_out(tx_data_lane),
    .tx_valid_out(tx_valid),
    .tx_k_out(tx_k),
    
    // RX Interface
    .rx_data_in(rx_data_lane),
    .rx_valid_in(rx_valid),
    .rx_k_in(rx_k),
    
    .rx_data_out(phy_rx_data),
    .rx_valid_out(phy_rx_valid),
    .rx_k_out(phy_rx_k)
);

// ============================================
// DATA LINK LAYER INSTANCE
// ============================================
pcie_dllp_handler dll_inst (
    .clk(clk),
    .rst_n(rst_n),
    
    // TX path from TL
    .tx_data_in(phy_tx_data),
    .tx_valid_in(phy_tx_valid),
    
    .tx_data_out(dll_tx_data),
    .tx_valid_out(dll_tx_valid),
    
    // RX path from PHY
    .rx_data_in(phy_rx_data),
    .rx_valid_in(phy_rx_valid),
    
    .rx_data_out(dll_rx_data),
    .rx_valid_out(dll_rx_valid),
    
    // Control
    .link_up(link_up_reg),
    .flow_control_ready()
);

// ============================================
// LANE ALIGNMENT & COMMA DETECTION
// ============================================
integer lane_idx;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        lane_aligned <= 4'h0;
        comma_detect <= 4'h0;
    end else begin
        // Detect K28.5 comma pattern (0xBC) in all lanes
        for (lane_idx = 0; lane_idx < LANES; lane_idx = lane_idx + 1) begin
            if (rx_valid[lane_idx] && (rx_data_lane[lane_idx] == 8'hBC)) begin
                comma_detect[lane_idx] <= 1'b1;
                lane_aligned[lane_idx] <= 1'b1;
            end else if (!rx_valid[lane_idx]) begin
                lane_aligned[lane_idx] <= 1'b0;
            end
        end
    end
end

// ============================================
// LTSSM STATE MACHINE
// ============================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ltssm_current_state <= LTSSM_DETECT;
    end else begin
        ltssm_current_state <= ltssm_next_state;
    end
end

always @(*) begin
    ltssm_next_state = ltssm_current_state;
    
    case (ltssm_current_state)
        LTSSM_DETECT: begin
            // Wait for all lanes to align
            if (lane_aligned == 4'hF) begin
                ltssm_next_state = LTSSM_POLLING;
            end
        end
        
        LTSSM_POLLING: begin
            // Perform speed negotiation
            // For Gen 4: Send TS1/TS2 ordered sets
            ltssm_next_state = LTSSM_CONFIG;
        end
        
        LTSSM_CONFIG: begin
            // Configure link and lanes
            // Exchange device capabilities
            ltssm_next_state = LTSSM_L0;
        end
        
        LTSSM_L0: begin
            // Normal operation
            // Return to RECOVERY on error
            ltssm_next_state = LTSSM_L0;
        end
        
        LTSSM_RECOVERY: begin
            // Error recovery
            ltssm_next_state = LTSSM_L0;
        end
        
        default: begin
            ltssm_next_state = LTSSM_DETECT;
        end
    endcase
end

// ============================================
// STATUS SIGNALS
// ============================================
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        link_up_reg <= 1'b0;
        link_speed_reg <= 2'b11;        // Gen 4
        lanes_active_reg <= 4'h0;
    end else begin
        // Update link status based on LTSSM state
        if (ltssm_current_state == LTSSM_L0) begin
            link_up_reg <= 1'b1;
            lanes_active_reg <= lane_aligned;
            link_speed_reg <= 2'b11;    // Gen 4 = 16 GT/s
        end else begin
            link_up_reg <= 1'b0;
            lanes_active_reg <= 4'h0;
        end
    end
end

// ============================================
// TX PATH (PHY to User)
// ============================================
assign tx_tlp_ready = link_up_reg && tx_tlp_valid;
assign phy_tx_valid = tx_tlp_ready ? 4'hF : 4'h0;

// Simple TLP passthrough (can be extended)
assign phy_tx_data[0] = tx_tlp_data[7:0];
assign phy_tx_data[1] = tx_tlp_data[15:8];
assign phy_tx_data[2] = tx_tlp_data[23:16];
assign phy_tx_data[3] = tx_tlp_data[31:24];

// ============================================
// RX PATH (User receives from PHY)
// ============================================
assign rx_tlp_valid = link_up_reg && dll_rx_valid[0];
assign rx_tlp_data = {dll_rx_data[3], dll_rx_data[2], dll_rx_data[1], dll_rx_data[0]};

// ============================================
// OUTPUT ASSIGNMENTS
// ============================================
assign link_up = link_up_reg;
assign link_speed = link_speed_reg;
assign lanes_active = lanes_active_reg;
assign ltssm_state = ltssm_current_state;

endmodule

// ============================================
// PHY LAYER MODULE
// ============================================
module pcie_phy_layer #(
    parameter LANES = 4
) (
    input clk,
    input rst_n,
    
    // TX from higher layer
    input [7:0] tx_data_in [0:LANES-1],
    input [LANES-1:0] tx_valid_in,
    input [LANES-1:0] tx_k_in,
    
    // TX to physical medium
    output [7:0] tx_data_out [0:LANES-1],
    output [LANES-1:0] tx_valid_out,
    output [LANES-1:0] tx_k_out,
    
    // RX from physical medium
    input [7:0] rx_data_in [0:LANES-1],
    input [LANES-1:0] rx_valid_in,
    input [LANES-1:0] rx_k_in,
    
    // RX to higher layer
    output [7:0] rx_data_out [0:LANES-1],
    output [LANES-1:0] rx_valid_out,
    output [LANES-1:0] rx_k_out
);

integer i;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        for (i = 0; i < LANES; i = i + 1) begin
            // Reset outputs
        end
    end else begin
        // Pipeline TX data
        for (i = 0; i < LANES; i = i + 1) begin
            // Apply 8b/10b encoding if needed
            // For now, pass-through
        end
    end
end

// TX pass-through
assign tx_data_out = tx_data_in;
assign tx_valid_out = tx_valid_in;
assign tx_k_out = tx_k_in;

// RX pass-through with alignment
assign rx_data_out = rx_data_in;
assign rx_valid_out = rx_valid_in;
assign rx_k_out = rx_k_in;

endmodule

// ============================================
// DLLP HANDLER MODULE
// ============================================
module pcie_dllp_handler (
    input clk,
    input rst_n,
    
    // TX path
    input [7:0] tx_data_in [0:3],
    input [3:0] tx_valid_in,
    
    output [7:0] tx_data_out [0:3],
    output [3:0] tx_valid_out,
    
    // RX path
    input [7:0] rx_data_in [0:3],
    input [3:0] rx_valid_in,
    
    output [7:0] rx_data_out [0:3],
    output [3:0] rx_valid_out,
    
    // Control
    input link_up,
    output flow_control_ready
);

reg [15:0] tx_sequence_num;
reg [15:0] rx_sequence_num;
reg [3:0] flow_credits;

always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        tx_sequence_num <= 16'h0;
        rx_sequence_num <= 16'h0;
        flow_credits <= 4'hF;
    end else if (link_up) begin
        // Increment sequence numbers on valid transfers
        if (tx_valid_in[0]) tx_sequence_num <= tx_sequence_num + 1;
        if (rx_valid_in[0]) rx_sequence_num <= rx_sequence_num + 1;
    end
end

// Simple pass-through with credit management
assign tx_data_out = tx_data_in;
assign tx_valid_out = tx_valid_in & {4{link_up}};
assign rx_data_out = rx_data_in;
assign rx_valid_out = rx_valid_in & {4{link_up}};
assign flow_control_ready = (flow_credits > 0);

endmodule
