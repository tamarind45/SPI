module spi_slave_top (
  input  logic        i_clk,
  input  logic        i_rst,
  // Cau hinh
  input  logic        i_cpol,
  input  logic        i_cpha,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,       // so bit - 1
  input  logic [63:0] i_default_tx,  // gui khi TX FIFO rong
  // TX FIFO
  input  logic        i_wr,
  input  logic [63:0] i_wr_data,
  output logic        o_tx_full,
  // RX FIFO
  input  logic        i_rd,
  output logic [63:0] o_rd_data,
  output logic        o_rx_empty,
  // Trang thai
  output logic        o_busy,
  output logic        o_rx_overrun,
  output logic        o_tx_underrun,
  output logic        o_frame_err,
  input  logic        i_clr_flags,
  // Chan SPI
  input  logic        i_sclk,
  input  logic        i_mosi,
  input  logic        i_ss_n,
  output logic        o_miso,
  output logic        o_miso_oe
);

//*******************Declaration*******************//
  wire [63:0] tx_head;
  wire [63:0] tx_data;
  wire [63:0] rx_word;
  wire        tx_empty, rx_full;
  wire        tx_req, tx_used, tx_pop;
  wire        rx_valid, frame_err;
  wire        had_data;     // word dang nam trong tx_reg lay tu FIFO
  wire        und_set, ovr_set;
//*************************************************//

//*******************Combinational Logic*************//
  assign tx_data = tx_empty ? i_default_tx : tx_head;
  assign tx_pop  = tx_used & had_data;    // chi pop khi word thuc su duoc gui
  assign und_set = tx_used & ~had_data;   // da gui default
  assign ovr_set = rx_valid & rx_full;    // nhan xong ma RX day -> mat word
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  fifo #(.WIDTH(64)) u_tx_fifo (.i_clk(i_clk), .i_rst(i_rst), .i_wr(i_wr), .i_w_data(i_wr_data), .i_rd(tx_pop), .o_r_data(tx_head), .o_full(o_tx_full), .o_empty(tx_empty));
  spi_slave u_spi_slave (.i_clk(i_clk), .i_rst(i_rst), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_sclk(i_sclk), .i_mosi(i_mosi), .i_ss_n(i_ss_n), .o_miso(o_miso), .o_miso_oe(o_miso_oe), .i_tx_data(tx_data), .o_tx_req(tx_req), .o_tx_used(tx_used), .o_rx_data(rx_word), .o_rx_valid(rx_valid), .o_busy(o_busy), .o_frame_err(frame_err));
  fifo #(.WIDTH(64)) u_rx_fifo (.i_clk(i_clk), .i_rst(i_rst), .i_wr(rx_valid), .i_w_data(rx_word), .i_rd(i_rd), .o_r_data(o_rd_data), .o_full(rx_full), .o_empty(o_rx_empty));
  d_ff #(.WIDTH(1)) u_had_data  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(tx_req), .i_d(~tx_empty), .o_q(had_data));
  d_ff #(.WIDTH(1)) u_overrun   (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(ovr_set | i_clr_flags),   .i_d(ovr_set),   .o_q(o_rx_overrun));  // set uu tien hon clear
  d_ff #(.WIDTH(1)) u_underrun  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(und_set | i_clr_flags),   .i_d(und_set),   .o_q(o_tx_underrun));
  d_ff #(.WIDTH(1)) u_frame_err (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(frame_err | i_clr_flags), .i_d(frame_err), .o_q(o_frame_err));
//*************************************************//

endmodule