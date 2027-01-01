module tx_reg (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic [63:0] i_din,
  input  logic        i_shift_en,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,
  input  logic        i_load,
  output logic        o_mosi
);

//*******************Declaration*******************//
  wire [63:0] shifted_din; // so bit can shift = 64 - (nbits + 1) = 63 - nbits = ~nbits
  wire [63:0] din_rev;
  wire [63:0] d_temp0;
  wire [63:0] d_temp1;
  wire [63:0] q_temp;
  wire        en_i;
  genvar      i;
//*************************************************//

//*******************Combinational Logic*************//
  generate
    for (i = 0; i < 64; i = i + 1) begin : gen_rev
      assign din_rev[i] = i_din[63 - i]; // dao ca 64 bit de LSB len bit 63
    end
  endgenerate

  assign en_i   = i_load | i_shift_en;
  assign o_mosi = q_temp[63]; // noi thang FF cao nhat ra o_mosi
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  leftshift_64bits      u_leftshift (.i_a(i_din), .i_b(~i_nbits), .o_y(shifted_din));
  Mux2to1 #(.WIDTH(64)) u_mux_mode  (.i_d0(shifted_din), .i_d1(din_rev), .i_sel(i_lsb_first), .o_y(d_temp0));

  generate
    for (i = 0; i < 64; i = i + 1) begin : gen_tx_shift
      if (i == 0) begin : gen_lsb
        Mux2to1 #(.WIDTH(1)) u_mux_load (.i_d0(1'b0),        .i_d1(d_temp0[i]), .i_sel(i_load), .o_y(d_temp1[i])); // bit 0 dich vao 0
      end else begin : gen_bit
        Mux2to1 #(.WIDTH(1)) u_mux_load (.i_d0(q_temp[i-1]), .i_d1(d_temp0[i]), .i_sel(i_load), .o_y(d_temp1[i])); // noi q_temp[i-1] qua mux vao d_ff[i]
      end
      d_ff #(.WIDTH(1)) u_tx_dff (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(en_i), .i_d(d_temp1[i]), .o_q(q_temp[i]));
    end
  endgenerate
//*************************************************//

endmodule