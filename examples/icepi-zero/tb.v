`timescale 1ns / 1ps
`default_nettype none
module tb;
  reg        clk = 0;
  reg        locked = 0;
  wire [4:0] led;
  blinky dut (
      .clk   (clk),
      .locked(locked),
      .led   (led)
  );
  always #40 clk = ~clk;

  initial begin
    // Keep the program and branch targets intact, shorten the inner delay.
    #1 dut.rom[9] = 16'h7203;
    repeat (5) @(negedge clk);
    locked = 1;
    repeat (10000) @(posedge clk);
    $fatal(1, "Timeout waiting for LED writes");
  end

  integer writes = 0;
  integer cycles = 0;
  always @(posedge clk) begin
    cycles = cycles + 1;
    if (dut.enable && !dut.write_n) begin
      if (dut.addr !== 32'h1000 || dut.lds_n !== 1'b0) $fatal(1, "Unexpected write at %h", dut.addr);
      #1;
      if (led !== (writes[0] ? 5'h00 : 5'h1f)) $fatal(1, "Unexpected LED value %b", led);
      $display("cycle %0d, LED %b", cycles, led);
      writes = writes + 1;
      if (writes == 4) begin
        $display("PASS");
        $finish;
      end
    end
  end
endmodule

`default_nettype wire
// @formatter: verible
