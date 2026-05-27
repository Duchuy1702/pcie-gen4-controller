// PCIe Data Link Layer Packet (DLLP) Handler
// Handles ACK/NAK, Flow Control, Power Management

module dllp_handler (
  input clk,
  input rst_n,
  input rx_valid,
  input [127:0] rx_data,
  output reg tx_valid,
  output reg [127:0] tx_data,
  output [3:0] flow_control_credits
);

  // DLLP packet format
  localparam DLLP_SIZE = 16;  // 16 bytes
  localparam DLLP_ACK = 8'h00;
  localparam DLLP_NAK = 8'h10;
  localparam DLLP_FC = 8'h50;
  localparam DLLP_PM = 0x08;
  
  reg [3:0] flow_credits_reg;
  reg [7:0] dllp_type;
  
  assign flow_control_credits = flow_credits_reg;
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      flow_credits_reg <= 4'hF;  // Initial credits
      tx_valid <= 1'b0;
      dllp_type <= 8'h00;
    end else begin
      if (rx_valid) begin
        dllp_type <= rx_data[7:0];
        
        case (rx_data[7:0])
          DLLP_FC: begin
            // Update flow control credits
            flow_credits_reg <= rx_data[11:8];
            tx_valid <= 1'b1;
            tx_data <= {rx_data[127:16], DLLP_ACK, 8'h00};
          end
          
          DLLP_ACK: begin
            // Acknowledge received
            tx_valid <= 1'b0;
          end
          
          DLLP_NAK: begin
            // Negative Acknowledge - need to retransmit
            tx_valid <= 1'b1;
          end
          
          default: tx_valid <= 1'b0;
        endcase
      end else begin
        tx_valid <= 1'b0;
      end
    end
  end

endmodule
