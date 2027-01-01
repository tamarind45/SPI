module leftshift_64bits (
  input  logic [63:0] i_a,
  input  logic [5:0]  i_b,
  output logic [63:0] o_y
);

//*******************Declaration*******************//
  wire [63:0] data_temp [5:0];
//*************************************************//

//*******************Combinational Logic*************//
  assign data_temp[0] = i_b[0] ? {i_a[62:0],          1'b0 } : i_a;
  assign data_temp[1] = i_b[1] ? {data_temp[0][61:0], 2'b0 } : data_temp[0];
  assign data_temp[2] = i_b[2] ? {data_temp[1][59:0], 4'b0 } : data_temp[1];
  assign data_temp[3] = i_b[3] ? {data_temp[2][55:0], 8'b0 } : data_temp[2];
  assign data_temp[4] = i_b[4] ? {data_temp[3][47:0], 16'b0} : data_temp[3];
  assign data_temp[5] = i_b[5] ? {data_temp[4][31:0], 32'b0} : data_temp[4];

  assign o_y = data_temp[5];
//*************************************************//

endmodule