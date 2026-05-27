// PCIe Gen 4 PHY TX Layer
// 8b/10b encoding with de-emphasis control

module phy_tx (
  input clk,
  input rst_n,
  input [63:0] tx_data_in,
  input tx_valid_in,
  output reg tx_ready_out,
  output [7:0] tx_data_lane0,
  output [7:0] tx_data_lane1,
  output [7:0] tx_data_lane2,
  output [7:0] tx_data_lane3,
  output [3:0] tx_valid,
  output [3:0] tx_k
);

  // 8b/10b encoder instances for each lane
  wire [9:0] encoded_lane0, encoded_lane1, encoded_lane2, encoded_lane3;
  wire [1:0] k_chars;
  
  pcie_8b10b_codec encoder0 (
    .clk(clk),
    .rst_n(rst_n),
    .data_in(tx_data_in[7:0]),
    .is_k(1'b0),
    .data_out(encoded_lane0),
    .is_k_out(tx_k[0])
  );
  
  pcie_8b10b_codec encoder1 (
    .clk(clk),
    .rst_n(rst_n),
    .data_in(tx_data_in[15:8]),
    .is_k(1'b0),
    .data_out(encoded_lane1),
    .is_k_out(tx_k[1])
  );
  
  pcie_8b10b_codec encoder2 (
    .clk(clk),
    .rst_n(rst_n),
    .data_in(tx_data_in[23:16]),
    .is_k(1'b0),
    .data_out(encoded_lane2),
    .is_k_out(tx_k[2])
  );
  
  pcie_8b10b_codec encoder3 (
    .clk(clk),
    .rst_n(rst_n),
    .data_in(tx_data_in[31:24]),
    .is_k(1'b0),
    .data_out(encoded_lane3),
    .is_k_out(tx_k[3])
  );
  
  assign tx_data_lane0 = encoded_lane0[7:0];
  assign tx_data_lane1 = encoded_lane1[7:0];
  assign tx_data_lane2 = encoded_lane2[7:0];
  assign tx_data_lane3 = encoded_lane3[7:0];
  assign tx_valid = {4{tx_valid_in}};
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      tx_ready_out <= 1'b1;
    else
      tx_ready_out <= 1'b1;  // Always ready for now
  end

endmodule
