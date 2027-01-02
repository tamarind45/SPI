module Mux4to1 #(
	parameter WIDTH = 32
)(
	input  wire [WIDTH-1:0] d_i[3:0],
	input  wire [1:0]       s_i,
	output reg  [WIDTH-1:0] y_o
);

	// Declaration
	wire [WIDTH-1:0] d_i_temp_1[1:0];

	// Mux 4/2 = 2
	assign d_i_temp_1[0] = (d_i[0] & {WIDTH{~s_i[0]}})
	                     | (d_i[1] & {WIDTH{ s_i[0]}});

	assign d_i_temp_1[1] = (d_i[2] & {WIDTH{~s_i[0]}})
	                     | (d_i[3] & {WIDTH{ s_i[0]}});

	// Mux 2/2 = 1
	always_comb begin : outputsignal
		y_o = (d_i_temp_1[0] & {WIDTH{~s_i[1]}})
		    | (d_i_temp_1[1] & {WIDTH{ s_i[1]}});
	end

endmodule