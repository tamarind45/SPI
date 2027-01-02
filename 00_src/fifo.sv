module fifo #(
  parameter WIDTH = 8       // do rong du lieu (8 bit, hoac rong hon neu luu them co loi)
)(
  // System signals
  input  logic             i_clk,
  input  logic             i_rst,

  // Write side
  input  logic             i_wr,        // 1: ghi i_w_data vao FIFO (bo qua neu o_full = 1)
  input  logic [WIDTH-1:0] i_w_data,

  // Read side
  input  logic             i_rd,        // 1: bo phan tu dau FIFO (bo qua neu o_empty = 1)
  output logic [WIDTH-1:0] o_r_data,    // phan tu dau FIFO, luon hien thi o r_ptr, khong can cho i_rd

  // Status outputs
  output logic             o_full,      // 1: FIFO day, khong ghi them duoc
  output logic             o_empty      // 1: FIFO rong, khong co du lieu de doc
);

// ============================================================================
// NOTE: FIFO 4 phan tu (hang doi vong), con tro 3 bit
//   wr_counter, rd_counter : bo dem 3 bit; [1:0] chon o (0..3), [2] la bit "vong"
//   Cung o, cung vong (3 bit giong het)  -> rong (empty)
//   Cung o, khac vong (bit [2] khac nhau) -> day  (full)
//   Con tro chi nhich khi hop le: wr_en = i_wr & ~full, rd_en = i_rd & ~empty
// ============================================================================

//*******************Declaration*******************//

  reg  [WIDTH-1:0] register [3:0];   // 4 thanh ghi luu du lieu

  wire [2:0]       wr_counter;       // con tro ghi
  wire [2:0]       rd_counter;       // con tro doc
  wire [3:0]       en_temp;          // decoder: chon thanh ghi duoc ghi
  wire             full, empty;
  wire             wr_en, rd_en;

//*************************************************//

//*******************Combinational Logic*************//

  assign full  =  (wr_counter[2] ^ rd_counter[2]) & ~|(wr_counter[1:0] ^ rd_counter[1:0]);   // cung o, khac vong
  assign empty = ~(wr_counter[2] ^ rd_counter[2]) & ~|(wr_counter[1:0] ^ rd_counter[1:0]);   // cung o, cung vong

  assign wr_en = i_wr & ~full;       // chi ghi khi chua day
  assign rd_en = i_rd & ~empty;      // chi bo phan tu dau khi chua rong

  assign o_full  = full;
  assign o_empty = empty;

//*************************************************//

//*******************Sequential Logic****************//

  always_ff @(posedge i_clk or posedge i_rst) begin
    if (i_rst) begin
      for (int i = 0; i < 4; i++) begin
        register[i] <= '0;
      end
    end else begin
      for (int i = 0; i < 4; i++) begin             // i = 0: ca 4 o deu ghi duoc (khac regfile, khong co x0)
        if (en_temp[i] && wr_en) begin
          register[i] <= i_w_data;
        end
      end
    end
  end

//*************************************************//

//*******************Module**************************//

  counter_nbits #(.WIDTH(3))  u_wr_cnt (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(wr_en), .o_count(wr_counter));   // con tro ghi
  counter_nbits #(.WIDTH(3))  u_rd_cnt (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(rd_en), .o_count(rd_counter));   // con tro doc

  Decoder2to4 u_dec    (.d_i(wr_counter[1:0]), .y_o(en_temp));                                              // chon o ghi theo con tro ghi

  Mux4to1 #(.WIDTH(WIDTH)) u_mux (.d_i(register), .s_i(rd_counter[1:0]), .y_o(o_r_data));                   // doc o theo con tro doc

//*************************************************//

endmodule