// PCIe Gen 4 x4 Controller Testbench

`timescale 1ns/1ps

module testbench ();

  reg clk;
  reg rst_n;
  wire link_up;
  wire [1:0] link_speed;
  wire [3:0] lanes_active;
  wire [2:0] ltssm_state;
  
  // TX Interface
  reg tx_tlp_valid;
  wire tx_tlp_ready;
  reg [127:0] tx_tlp_data;
  reg [3:0] tx_tlp_first;
  reg [3:0] tx_tlp_last;
  
  // RX Interface
  wire rx_tlp_valid;
  reg rx_tlp_ready;
  wire [127:0] rx_tlp_data;
  wire [3:0] rx_tlp_first;
  wire [3:0] rx_tlp_last;
  
  // PHY Signals
  wire [7:0] tx_data_lane0, tx_data_lane1, tx_data_lane2, tx_data_lane3;
  wire [3:0] tx_valid, tx_k;
  reg [7:0] rx_data_lane0, rx_data_lane1, rx_data_lane2, rx_data_lane3;
  reg [3:0] rx_valid, rx_k;
  
  // Instantiate DUT
  pcie_gen4_controller dut (
    .clk(clk),
    .rst_n(rst_n),
    .tx_data_lane0(tx_data_lane0),
    .tx_data_lane1(tx_data_lane1),
    .tx_data_lane2(tx_data_lane2),
    .tx_data_lane3(tx_data_lane3),
    .tx_valid(tx_valid),
    .tx_k(tx_k),
    .rx_data_lane0(rx_data_lane0),
    .rx_data_lane1(rx_data_lane1),
    .rx_data_lane2(rx_data_lane2),
    .rx_data_lane3(rx_data_lane3),
    .rx_valid(rx_valid),
    .rx_k(rx_k),
    .tx_tlp_valid(tx_tlp_valid),
    .tx_tlp_ready(tx_tlp_ready),
    .tx_tlp_data(tx_tlp_data),
    .tx_tlp_first(tx_tlp_first),
    .tx_tlp_last(tx_tlp_last),
    .rx_tlp_valid(rx_tlp_valid),
    .rx_tlp_ready(rx_tlp_ready),
    .rx_tlp_data(rx_tlp_data),
    .rx_tlp_first(rx_tlp_first),
    .rx_tlp_last(rx_tlp_last),
    .link_up(link_up),
    .link_speed(link_speed),
    .lanes_active(lanes_active),
    .ltssm_state(ltssm_state)
  );
  
  // Clock generation
  always begin
    clk = 1'b0;
    #2 clk = 1'b1;
    #2;
  end
  
  initial begin
    $dumpfile("pcie_gen4.vcd");
    $dumpvars(0, testbench);
    
    // Initialize signals
    rst_n = 1'b0;
    tx_tlp_valid = 1'b0;
    rx_tlp_ready = 1'b1;
    rx_data_lane0 = 8'h00;
    rx_data_lane1 = 8'h00;
    rx_data_lane2 = 8'h00;
    rx_data_lane3 = 8'h00;
    rx_valid = 4'h0;
    rx_k = 4'h0;
    
    // Reset sequence
    repeat (10) @(posedge clk);
    rst_n = 1'b1;
    
    $display("[%t] PCIe Gen 4 Controller Test Started", $time);
    
    // Wait for link training
    repeat (100) @(posedge clk);
    
    // Inject K28.5 patterns for lane alignment
    $display("[%t] Injecting K28.5 comma patterns for lane alignment", $time);
    rx_data_lane0 = 8'hBC;
    rx_k = 4'h1;
    repeat (20) @(posedge clk);
    
    // Start LTSSM
    rx_valid = 4'hF;
    repeat (100) @(posedge clk);
    
    // Send TLP packet
    $display("[%t] Sending TLP packet", $time);
    tx_tlp_valid = 1'b1;
    tx_tlp_data = 128'hDEADBEEFCAFEBABEDEADBEEFCAFEBABE;
    tx_tlp_first = 4'b0001;
    tx_tlp_last = 4'b1000;
    @(posedge clk);
    tx_tlp_valid = 1'b0;
    
    // Monitor outputs
    repeat (50) @(posedge clk);
    
    $display("[%t] Test Complete", $time);
    $display("Link Status: %s", link_up ? "UP" : "DOWN");
    $display("Link Speed: %s", link_speed == 2'b11 ? "Gen 4 (16 GT/s)" : "Other");
    $display("Active Lanes: %d", lanes_active);
    $display("LTSSM State: %d", ltssm_state);
    
    $finish;
  end
  
  // Monitor
  always @(posedge clk) begin
    if (ltssm_state != 3'b000) begin
      $display("[%t] LTSSM: %d | Link: %s | Lanes: %d | TX Valid: %b | RX Valid: %b",
        $time, ltssm_state, link_up ? "UP" : "DOWN", lanes_active, tx_valid, rx_valid);
    end
  end

endmodule
