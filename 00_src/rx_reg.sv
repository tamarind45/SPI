module rx_reg (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_clr,
  input  logic        i_sample_en,
  input  logic        i_miso,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,
  output logic [63:0] o_dout
);

//*******************Declaration*******************//
  wire        miso_temp0;
  wire        miso_temp1;
  wire [63:0] dout_temp;
  wire [63:0] dout_temp_shifted;
  wire [63:0] dout_inv;
  genvar      i;
//*************************************************//

//*******************Combinational Logic*************//
  generate
    for (i = 0; i < 64; i = i + 1) begin : gen_rev
      assign dout_inv[i] = dout_temp_shifted[63 - i]; // dao thu tu 64 bit cho LSB-first
    end
  endgenerate
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  // Dong bo 2 FF chong metastable cho i_miso
  d_ff #(.WIDTH(1)) u_miso_sync0 (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(i_miso),     .o_q(miso_temp0));
  d_ff #(.WIDTH(1)) u_miso_sync1 (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(miso_temp0), .o_q(miso_temp1));

  // Thanh ghi dich nhan 64-bit (MSB-first dich trai vao bit 0)
  shiftreg_nbits #(.WIDTH(64)) u_rx_shift (.i_clk(i_clk), .i_rst(i_rst), .i_clr(i_clr), .i_en(i_sample_en), .i_sin(miso_temp1), .o_dout(dout_temp));

  // Dich trai ~i_nbits de can sat MSB roi dao 64 bit cho LSB-first
  leftshift_64bits      u_leftshift (.i_a(dout_temp), .i_b(~i_nbits), .o_y(dout_temp_shifted));
  Mux2to1 #(.WIDTH(64)) u_mux_out   (.i_d0(dout_temp), .i_d1(dout_inv), .i_sel(i_lsb_first), .o_y(o_dout));
//*************************************************//

endmodule