module spi_master_top (
  input  logic        i_clk,
  input  logic        i_rst,
  // Cau hinh
  input  logic        i_cpol,
  input  logic        i_cpha,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,       // so bit truyen - 1
  input  logic [15:0] i_dvsr,        // >= 2 (do 2 FF dong bo miso)
  input  logic [15:0] i_ss_setup,
  input  logic [15:0] i_ss_hold,
  input  logic [15:0] i_ss_turn,
  // TX FIFO
  input  logic        i_wr,
  input  logic [63:0] i_wr_data,
  input  logic [1:0]  i_wr_sel,
  input  logic        i_wr_cont,
  output logic        o_tx_full,
  // RX FIFO
  input  logic        i_rd,
  output logic [63:0] o_rd_data,
  output logic        o_rx_empty,
  // Trang thai
  output logic        o_busy,
  output logic        o_overrun,
  input  logic        i_clr_flags,
  // Chan SPI
  input  logic        i_miso,
  output logic        o_sclk,
  output logic        o_mosi,
  output logic [3:0]  o_ss_n
);

//*******************Declaration*******************//
  wire [66:0] tx_head;      // {cont, sel, data}
  wire        tx_empty;
  wire        tx_pop;
  wire        rx_full;
  wire [63:0] rx_word;
  wire        start;
  wire        ready;
  wire        done_tick;
  wire        ovr_set;
//*************************************************//

//*******************Combinational Logic*************//
  assign start   = ~tx_empty;           // co data la tu truyen
  assign tx_pop  = ready & start;       // pop dung luc master load
  assign ovr_set = done_tick & rx_full; // nhan xong ma RX day -> mat word
  assign o_busy  = ~ready | ~tx_empty;  // con word dang gui hoac dang cho
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  fifo #(.WIDTH(67)) u_tx_fifo (.i_clk(i_clk), .i_rst(i_rst), .i_wr(i_wr), .i_w_data({i_wr_cont, i_wr_sel, i_wr_data}), .i_rd(tx_pop), .o_r_data(tx_head), .o_full(o_tx_full), .o_empty(tx_empty));
  spi_master u_spi_master (.i_clk(i_clk), .i_rst(i_rst), .i_start(start), .i_cont(tx_head[66]), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_dvsr(i_dvsr), .i_ss_setup(i_ss_setup), .i_ss_hold(i_ss_hold), .i_ss_turn(i_ss_turn), .i_slave_sel(tx_head[65:64]), .i_din(tx_head[63:0]), .i_miso(i_miso), .o_dout(rx_word), .o_ready(ready), .o_done_tick(done_tick), .o_sclk(o_sclk), .o_mosi(o_mosi), .o_ss_n(o_ss_n));
  fifo #(.WIDTH(64)) u_rx_fifo (.i_clk(i_clk), .i_rst(i_rst), .i_wr(done_tick), .i_w_data(rx_word), .i_rd(i_rd), .o_r_data(o_rd_data), .o_full(rx_full), .o_empty(o_rx_empty));
  d_ff #(.WIDTH(1)) u_overrun (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(ovr_set | i_clr_flags), .i_d(ovr_set), .o_q(o_overrun)); // set uu tien hon clear
//*************************************************//

endmodule