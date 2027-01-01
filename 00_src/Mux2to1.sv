module Mux2to1 #(
  parameter WIDTH = 64
) (
  input  logic [WIDTH-1:0] i_d0,
  input  logic [WIDTH-1:0] i_d1,
  input  logic             i_sel,
  output logic [WIDTH-1:0] o_y
);

//*******************Combinational Logic*************//
  assign o_y = (i_d0 & {WIDTH{~i_sel}}) | (i_d1 & {WIDTH{i_sel}});
//*************************************************//

endmodule