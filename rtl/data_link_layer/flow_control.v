// PCIe Flow Control Unit
// Manages Posted/Non-Posted/Completion credits

module flow_control (
  input clk,
  input rst_n,
  input [1:0] tlp_type,      // 00: Posted, 01: Non-Posted, 10: Completion
  input credit_valid,
  input [11:0] credit_value,
  output [11:0] posted_credits,
  output [11:0] non_posted_credits,
  output [11:0] completion_credits,
  output can_transmit
);

  // Credit registers for each TLP type
  reg [11:0] posted_cr;
  reg [11:0] non_posted_cr;
  reg [11:0] completion_cr;
  
  // Initial credits per PCIe spec
  localparam INIT_POSTED = 12'd64;
  localparam INIT_NON_POSTED = 12'd64;
  localparam INIT_COMPLETION = 12'd64;
  
  assign posted_credits = posted_cr;
  assign non_posted_credits = non_posted_cr;
  assign completion_credits = completion_cr;
  
  // Can transmit if credits available for TLP type
  assign can_transmit = 
    (tlp_type == 2'b00 && posted_cr > 0) ||
    (tlp_type == 2'b01 && non_posted_cr > 0) ||
    (tlp_type == 2'b10 && completion_cr > 0);
  
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      posted_cr <= INIT_POSTED;
      non_posted_cr <= INIT_NON_POSTED;
      completion_cr <= INIT_COMPLETION;
    end else if (credit_valid) begin
      case (tlp_type)
        2'b00: posted_cr <= posted_cr + credit_value;      // Posted
        2'b01: non_posted_cr <= non_posted_cr + credit_value;  // Non-Posted
        2'b10: completion_cr <= completion_cr + credit_value;  // Completion
        default: ;  // No update
      endcase
    end else begin
      // Decrement credits on transmission (simplified)
      if (can_transmit) begin
        case (tlp_type)
          2'b00: posted_cr <= posted_cr - 1'b1;
          2'b01: non_posted_cr <= non_posted_cr - 1'b1;
          2'b10: completion_cr <= completion_cr - 1'b1;
          default: ;
        endcase
      end
    end
  end

endmodule
