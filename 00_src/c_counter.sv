module c_counter (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_clr,
  output logic [15:0] o_counter
);

//*******************Declaration*******************//
  logic [15:0] counter_temp;
//*************************************************//

//*******************Combinational Logic*************//
  assign o_counter = counter_temp;
//*************************************************//

//*******************Module**************************//
  counter_nbits #(.WIDTH(16)) u_counter (.i_clk(i_clk), .i_rst(i_rst), .i_clr(i_clr), .i_en(1'b1), .o_count(counter_temp));
//*************************************************//

endmodule