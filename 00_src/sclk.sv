module sclk_gen (
  input  logic       i_clk,
  input  logic       i_rst,
  input  logic       i_cpol,
  input  logic       i_cpha,
  input  logic [1:0] i_pstate,
  output logic       o_sclk
);

//*******************Declaration*******************//
  wire sclk_temp;
//*************************************************//

//*******************Combinational Logic*************//
  assign sclk_temp = (~i_pstate[1] & ~i_pstate[0] & i_cpol) | (~i_pstate[1] & i_pstate[0] & ~i_cpol & i_cpha) | (i_pstate[1] & ~i_pstate[0] & ~i_cpol & ~i_cpha) | (i_pstate[1] & i_cpol & i_cpha) | (i_pstate[0] & i_cpol & ~i_cpha); // rut gon tu bia K (p1+ = i_pstate[1], p0+ = i_pstate[0])
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  d_ff #(.WIDTH(1)) u_sclk (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(sclk_temp), .o_q(o_sclk));
//*************************************************//

endmodule