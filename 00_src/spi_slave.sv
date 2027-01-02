module spi_slave (
  input  logic        i_clk,
  input  logic        i_rst,
  // Cau hinh
  input  logic        i_cpol,
  input  logic        i_cpha,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,       // so bit - 1
  // Chan SPI
  input  logic        i_sclk,
  input  logic        i_mosi,
  input  logic        i_ss_n,
  output logic        o_miso,
  output logic        o_miso_oe,
  // Du lieu
  input  logic [63:0] i_tx_data,
  output logic        o_tx_req,
  output logic        o_tx_used,
  output logic [63:0] o_rx_data,
  output logic        o_rx_valid,
  // Trang thai
  output logic        o_busy,
  output logic        o_frame_err
);

//*******************Declaration*******************//
  wire load_temp;
  wire shift_en_temp;
  wire sample_en_temp;
//*************************************************//

//*******************Combinational Logic*************//
  assign o_tx_req = load_temp;       // vua chot i_tx_data
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  slave_fsm u_slave_fsm (.i_clk(i_clk), .i_rst(i_rst), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_sclk(i_sclk), .i_ss_n(i_ss_n), .i_nbits(i_nbits), .o_load(load_temp), .o_shift_en(shift_en_temp), .o_tx_used(o_tx_used), .o_sample_en(sample_en_temp), .o_rx_valid(o_rx_valid), .o_busy(o_busy), .o_miso_oe(o_miso_oe), .o_frame_err(o_frame_err));
  tx_reg    u_tx_reg    (.i_clk(i_clk), .i_rst(i_rst), .i_din(i_tx_data), .i_shift_en(shift_en_temp), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_load(load_temp), .o_mosi(o_miso));
  rx_reg    u_rx_reg    (.i_clk(i_clk), .i_rst(i_rst), .i_clr(load_temp), .i_sample_en(sample_en_temp), .i_miso(i_mosi), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .o_dout(o_rx_data)); // i_mosi tho, rx_reg da co 2 FF dong bo
//*************************************************//

endmodule