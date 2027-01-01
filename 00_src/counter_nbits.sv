module counter_nbits #(
  parameter WIDTH = 16
) (
  input  logic         i_clk,
  input  logic         i_rst,
  input  logic         i_clr,
  input  logic         i_en,
  output logic [WIDTH-1:0] o_count
);

//*******************Declaration*******************//
  logic [WIDTH-1:0] q_temp;
  logic [WIDTH-1:0] qn_temp;
  logic [WIDTH-1:0] carry_temp;
//*************************************************//

//*******************Combinational Logic*************//
  assign o_count = q_temp;
//*************************************************//

//*******************Module**************************//
  genvar i;
  generate
    for (i = 0; i < WIDTH; i = i + 1) begin : gen_cnt
      if (i == 0) begin : gen_carry_init
        assign carry_temp[i] = 1'b1;
      end else begin : gen_carry_chain
        assign carry_temp[i] = carry_temp[i-1] & q_temp[i-1];
      end

      t_ff u_tff (
        .i_t   (carry_temp[i]),
        .i_clk (i_clk),
        .i_rst (i_rst),
        .i_clr (i_clr),
        .i_en  (i_en),
        .o_q   (q_temp[i]),
        .o_nq  (qn_temp[i])
      );
    end
  endgenerate
//*************************************************//

endmodule