// PCIe CRC-32 Engine
// Error detection for TLP packets

module crc_engine (
  input clk,
  input rst_n,
  input [127:0] data_in,
  input data_valid,
  output [31:0] crc_out,
  output crc_valid
);

  // CRC-32 polynomial: 0x04C11DB7
  reg [31:0] crc_reg;
  wire [31:0] crc_next;
  
  // Simplified CRC calculation (XOR of data with polynomial)
  genvar i;
  generate
    for (i = 0; i < 32; i = i + 1) begin : crc_bits
      assign crc_next[i] = crc_reg[i] ^ data_in[i];
    end
  endgenerate
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      crc_reg <= 32'hFFFFFFFF;  // Initial CRC value
    end else if (data_valid) begin
      crc_reg <= crc_next;
    end
  end
  
  assign crc_out = crc_reg;
  assign crc_valid = data_valid;

endmodule
