`default_nettype none

module top (
    input  wire       clk,
    output wire [4:0] led
);
  wire sys_clk;
  wire locked;
  pll clocks (
      .clkin  (clk),
      .clkout0(sys_clk),
      .locked (locked)
  );
  blinky system_i (
      .clk   (sys_clk),
      .locked(locked),
      .led   (led)
  );
endmodule

module blinky (
    input  wire       clk,
    input  wire       locked,
    output reg  [4:0] led
);
  // Release reset synchronously after the PLL has locked.
  reg [7:0] startup = 0;
  always @(posedge clk or negedge locked) begin
    if (!locked) startup <= 0;
    else startup <= {startup[6:0], 1'b1};
  end
  wire        reset_n = startup[7];

  wire [31:0] addr;
  wire [15:0] data_write;
  wire        write_n;
  wire        lds_n;

  // Present the address for one cycle, then consume the registered ROM data.
  reg         enable = 0;
  (* ram_style = "block" *)reg  [15:0] rom                  [0:1023];
  reg  [15:0] data_read;
  initial $readmemh("blinky.hex", rom);
  always @(posedge clk) begin
    data_read <= rom[addr[10:1]];
    enable    <= reset_n && !enable;
    if (!reset_n) led <= 0;
    else if (enable && !write_n && !lds_n && addr == 32'h1000) led <= data_write[4:0];
  end

  cpu68020 cpu (
      .clk       (clk),
      .reset_n   (reset_n),
      .enable    (enable),
      .addr      (addr),
      .data_read (data_read),
      .data_write(data_write),
      .write_n   (write_n),
      .lds_n     (lds_n)
  );
endmodule

// Keep the fixed mode and unused ports inside the optional mapping boundary.
module cpu68020 (
    input  wire        clk,
    input  wire        reset_n,
    input  wire        enable,
    input  wire [15:0] data_read,
    output wire [31:0] addr,
    output wire [15:0] data_write,
    output wire        write_n,
    output wire        lds_n
);
  TG68KdotC_Kernel kernel (
      .clk           (clk),
      .nReset        (reset_n),
      .clkena_in     (enable),
      .CPU           (2'b11),
      .IPL           (3'b111),
      .IPL_autovector(1'b1),
      .berr          (1'b0),
      .long_ack      (1'b0),
      .data_in_hi    (16'b0),
      .data_in       (data_read),
      .addr_out      (addr),
      .data_write    (data_write),
      .nWr           (write_n),
      .nLDS          (lds_n)
  );
endmodule

`default_nettype wire
// @formatter: verible
