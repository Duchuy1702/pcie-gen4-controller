// PCIe Gen 4 PHY RX Layer
// 8b/10b decoding with lane alignment

module phy_rx (
  input clk,
  input rst_n,
  input [7:0] rx_data_lane0,
  input [7:0] rx_data_lane1,
  input [7:0] rx_data_lane2,
  input [7:0] rx_data_lane3,
  input [3:0] rx_valid,
  input [3:0] rx_k,
  output [63:0] rx_data_out,
  output rx_valid_out,
  output lane_aligned
);

  // Lane alignment detection
  reg [7:0] align_counter;
  reg aligned;
  
  // K28.5 comma pattern for lane alignment
  localparam K28_5 = 8'hBC;
  
  // Check for K28.5 pattern
  wire k28_5_detected = (rx_k[0] && rx_data_lane0 == K28_5);
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aligned <= 1'b0;
      align_counter <= 8'h0;
    end else begin
      if (k28_5_detected) begin
        align_counter <= align_counter + 1'b1;
        if (align_counter >= 8'd16)  // Need 16 K28.5 patterns
          aligned <= 1'b1;
      end else begin
        align_counter <= 8'h0;
      end
    end
  end
  
  assign lane_aligned = aligned;
  assign rx_data_out = {rx_data_lane3, rx_data_lane2, rx_data_lane1, rx_data_lane0, 32'h0};
  assign rx_valid_out = |rx_valid;

endmodule
