module spi (
  input  logic             i_clk,
  input  logic             i_rst,
  // Cau hinh chung (chi doi khi da truyen xong)
  input  logic             i_cpol,
  input  logic             i_cpha,
  input  logic             i_lsb_first,
  input  logic [5:0]       i_nbits,          // so bit - 1
  // Cau hinh master
  input  logic [15:0]      i_dvsr,           // >= 5
  input  logic [15:0]      i_ss_setup,
  input  logic [15:0]      i_ss_hold,
  input  logic [15:0]      i_ss_turn,
  // Host cua master
  input  logic             i_m_wr,
  input  logic [63:0]      i_m_wr_data,
  input  logic [1:0]       i_m_wr_sel,
  input  logic             i_m_wr_cont,
  output logic             o_m_tx_full,
  input  logic             i_m_rd,
  output logic [63:0]      o_m_rd_data,
  output logic             o_m_rx_empty,
  output logic             o_m_busy,
  output logic             o_m_overrun,
  input  logic             i_m_clr_flags,
  // Host cua 4 slave (bit/word [i] = slave i)
  input  logic [3:0][63:0] i_s_default_tx,
  input  logic [3:0]       i_s_wr,
  input  logic [3:0][63:0] i_s_wr_data,
  output logic [3:0]       o_s_tx_full,
  input  logic [3:0]       i_s_rd,
  output logic [3:0][63:0] o_s_rd_data,
  output logic [3:0]       o_s_rx_empty,
  output logic [3:0]       o_s_busy,
  output logic [3:0]       o_s_rx_overrun,
  output logic [3:0]       o_s_tx_underrun,
  output logic [3:0]       o_s_frame_err,
  input  logic [3:0]       i_s_clr_flags
);

//*******************Declaration*******************//
  wire       sclk;
  wire       mosi;
  wire       miso;
  wire [3:0] ss_n;
  wire [3:0] miso_s;     // o_miso cua tung slave
  wire [3:0] miso_oe;
  genvar     i;
//*************************************************//

//*******************Combinational Logic*************//
  assign miso = |(miso_s & miso_oe);   // mux AND-OR thay cho tri-state
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  spi_master_top u_master (.i_clk(i_clk), .i_rst(i_rst), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_dvsr(i_dvsr), .i_ss_setup(i_ss_setup), .i_ss_hold(i_ss_hold), .i_ss_turn(i_ss_turn), .i_wr(i_m_wr), .i_wr_data(i_m_wr_data), .i_wr_sel(i_m_wr_sel), .i_wr_cont(i_m_wr_cont), .o_tx_full(o_m_tx_full), .i_rd(i_m_rd), .o_rd_data(o_m_rd_data), .o_rx_empty(o_m_rx_empty), .o_busy(o_m_busy), .o_overrun(o_m_overrun), .i_clr_flags(i_m_clr_flags), .i_miso(miso), .o_sclk(sclk), .o_mosi(mosi), .o_ss_n(ss_n));

  generate
    for (i = 0; i < 4; i = i + 1) begin : gen_slave
      spi_slave_top u_slave (.i_clk(i_clk), .i_rst(i_rst), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_default_tx(i_s_default_tx[i]), .i_wr(i_s_wr[i]), .i_wr_data(i_s_wr_data[i]), .o_tx_full(o_s_tx_full[i]), .i_rd(i_s_rd[i]), .o_rd_data(o_s_rd_data[i]), .o_rx_empty(o_s_rx_empty[i]), .o_busy(o_s_busy[i]), .o_rx_overrun(o_s_rx_overrun[i]), .o_tx_underrun(o_s_tx_underrun[i]), .o_frame_err(o_s_frame_err[i]), .i_clr_flags(i_s_clr_flags[i]), .i_sclk(sclk), .i_mosi(mosi), .i_ss_n(ss_n[i]), .o_miso(miso_s[i]), .o_miso_oe(miso_oe[i]));
    end
  endgenerate
//*************************************************//

endmodule