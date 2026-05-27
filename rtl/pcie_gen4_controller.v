// PCIe Gen 4 x4 Integrated Controller
// Author: Duchuy1702
// Description: Top-level PCIe Gen 4 controller with x4 lanes
// Speed: 16 GT/s per lane (Gen 4)
// Data rate: 8 GB/s full duplex

module pcie_gen4_controller (
  // Clock and Reset
  input clk,              // 250 MHz reference clock
  input rst_n,            // Active-low reset
  
  // Physical Layer - TX Interface (x4 lanes)
  output [7:0] tx_data_lane0,
  output [7:0] tx_data_lane1,
  output [7:0] tx_data_lane2,
  output [7:0] tx_data_lane3,
  output [3:0] tx_valid,
  output [3:0] tx_k,      // K-character indicator
  
  // Physical Layer - RX Interface (x4 lanes)
  input [7:0] rx_data_lane0,
  input [7:0] rx_data_lane1,
  input [7:0] rx_data_lane2,
  input [7:0] rx_data_lane3,
  input [3:0] rx_valid,
  input [3:0] rx_k,
  
  // User TX Interface (TLP)
  input tx_tlp_valid,
  output tx_tlp_ready,
  input [127:0] tx_tlp_data,
  input [3:0] tx_tlp_first,
  input [3:0] tx_tlp_last,
  
  // User RX Interface (TLP)
  output rx_tlp_valid,
  input rx_tlp_ready,
  output [127:0] rx_tlp_data,
  output [3:0] rx_tlp_first,
  output [3:0] rx_tlp_last,
  
  // Status
  output link_up,
  output [1:0] link_speed,    // 2'b11 = Gen 4
  output [3:0] lanes_active,
  output [2:0] ltssm_state
);

  // Internal signals
  wire phy_tx_ready;
  wire phy_rx_valid;
  wire dll_ready;
  wire dll_valid;
  wire [127:0] dll_data;
  wire [3:0] flow_control_credits;
  
  // LTSSM State Machine
  reg [2:0] ltssm_state_reg;
  localparam LTSSM_DETECT = 3'b000;
  localparam LTSSM_POLLING = 3'b001;
  localparam LTSSM_CONFIG = 3'b010;
  localparam LTSSM_L0 = 3'b011;
  localparam LTSSM_ERROR = 3'b100;
  
  // Link Control
  reg [3:0] lanes_active_reg;
  reg link_up_reg;
  
  assign ltssm_state = ltssm_state_reg;
  assign link_up = link_up_reg;
  assign lanes_active = lanes_active_reg;
  assign link_speed = 2'b11;  // Gen 4
  
  // PHY Layer - TX Path
  phy_tx phy_tx_inst (
    .clk(clk),
    .rst_n(rst_n),
    .tx_data_in(tx_tlp_data[63:0]),
    .tx_valid_in(tx_tlp_valid),
    .tx_ready_out(tx_tlp_ready),
    .tx_data_lane0(tx_data_lane0),
    .tx_data_lane1(tx_data_lane1),
    .tx_data_lane2(tx_data_lane2),
    .tx_data_lane3(tx_data_lane3),
    .tx_valid(tx_valid),
    .tx_k(tx_k)
  );
  
  // PHY Layer - RX Path
  phy_rx phy_rx_inst (
    .clk(clk),
    .rst_n(rst_n),
    .rx_data_lane0(rx_data_lane0),
    .rx_data_lane1(rx_data_lane1),
    .rx_data_lane2(rx_data_lane2),
    .rx_data_lane3(rx_data_lane3),
    .rx_valid(rx_valid),
    .rx_k(rx_k),
    .rx_data_out(rx_tlp_data[63:0]),
    .rx_valid_out(rx_tlp_valid),
    .lane_aligned(lanes_active_reg[0])
  );
  
  // Data Link Layer
  dllp_handler dll_inst (
    .clk(clk),
    .rst_n(rst_n),
    .rx_valid(rx_tlp_valid),
    .rx_data(rx_tlp_data),
    .tx_valid(dll_valid),
    .tx_data(dll_data),
    .flow_control_credits(flow_control_credits)
  );
  
  // LTSSM State Machine
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ltssm_state_reg <= LTSSM_DETECT;
      link_up_reg <= 1'b0;
      lanes_active_reg <= 4'b0000;
    end else begin
      case (ltssm_state_reg)
        LTSSM_DETECT: begin
          lanes_active_reg <= 4'b0001;  // Lane 0 detected
          ltssm_state_reg <= LTSSM_POLLING;
        end
        
        LTSSM_POLLING: begin
          // Lane alignment successful
          if (lanes_active_reg[0]) begin
            lanes_active_reg <= 4'b1111;  // All 4 lanes active
            ltssm_state_reg <= LTSSM_CONFIG;
          end
        end
        
        LTSSM_CONFIG: begin
          // Configuration complete
          ltssm_state_reg <= LTSSM_L0;
        end
        
        LTSSM_L0: begin
          link_up_reg <= 1'b1;
          // Monitor for errors
          if (rx_valid == 4'b0000) begin
            ltssm_state_reg <= LTSSM_ERROR;
          end
        end
        
        LTSSM_ERROR: begin
          link_up_reg <= 1'b0;
          ltssm_state_reg <= LTSSM_DETECT;
        end
        
        default: ltssm_state_reg <= LTSSM_DETECT;
      endcase
    end
  end
  
  // Output assignments
  assign rx_tlp_first = 4'b0001;
  assign rx_tlp_last = 4'b1000;

endmodule
