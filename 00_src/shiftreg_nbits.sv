module shiftreg_nbits #(
  parameter WIDTH = 8
) (
  input  logic             i_clk,
  input  logic             i_rst,
  input  logic             i_clr,
  input  logic             i_en,
  input  logic             i_sin,
  output logic [WIDTH-1:0] o_dout
);

//*******************Declaration*******************//
  wire [WIDTH-1:0] q_temp;
  genvar           i;
//*************************************************//

//*******************Combinational Logic*************//
  assign o_dout = q_temp;
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  generate
    for (i = 0; i < WIDTH; i = i + 1) begin : gen_shift
      if (i == 0) begin : gen_lsb
        d_ff #(.WIDTH(1)) u_dff (.i_clk(i_clk), .i_rst(i_rst), .i_clr(i_clr), .i_en(i_en), .i_d(i_sin),       .o_q(q_temp[i])); // bit 0 nhan i_sin
      end else begin : gen_bit
        d_ff #(.WIDTH(1)) u_dff (.i_clk(i_clk), .i_rst(i_rst), .i_clr(i_clr), .i_en(i_en), .i_d(q_temp[i-1]), .o_q(q_temp[i])); // bit i nhan bit i-1
      end
    end
  endgenerate
//*************************************************//

endmodule