module spi_master (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_start,
  input  logic        i_cont,
  input  logic        i_cpol,
  input  logic        i_cpha,
  input  logic        i_lsb_first,
  input  logic [5:0]  i_nbits,
  input  logic [15:0] i_dvsr,
  input  logic [15:0] i_ss_setup,
  input  logic [15:0] i_ss_hold,
  input  logic [15:0] i_ss_turn,
  input  logic [1:0]  i_slave_sel,
  input  logic [63:0] i_din,
  input  logic        i_miso,
  output logic [63:0] o_dout,
  output logic        o_ready,
  output logic        o_done_tick,
  output logic        o_sclk,
  output logic        o_mosi,
  output logic [3:0]  o_ss_n
);

//*******************Declaration*******************//
  wire [15:0] counter_temp;
  wire        clr_temp;
  wire        shift_en_temp;
  wire        sample_en_temp;
  wire        load_temp;
  wire [1:0]  p_state_temp;
  wire        cpol_temp;
  wire        cpha_temp;
  wire        lsb_first_temp;
  wire [5:0]  nbits_temp;
//*************************************************//

//*******************Combinational Logic*************//

//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  c_counter  u_c_counter  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(clr_temp), .o_counter(counter_temp));
  master_fsm u_master_fsm (.i_clk(i_clk), .i_rst(i_rst), .i_start(i_start), .i_cont(i_cont), .i_cpol(i_cpol), .i_cpha(i_cpha), .i_lsb_first(i_lsb_first), .i_counter(counter_temp), .i_ss_setup(i_ss_setup), .i_ss_hold(i_ss_hold), .i_ss_turn(i_ss_turn), .i_dvsr(i_dvsr), .i_nbits(i_nbits), .i_slave_sel(i_slave_sel), .o_done_tick(o_done_tick), .o_ss_n(o_ss_n), .o_ready(o_ready), .o_shift_en(shift_en_temp), .o_sample_en(sample_en_temp), .o_clr(clr_temp), .o_p_state(p_state_temp), .o_load(load_temp), .o_cpol(cpol_temp), .o_cpha(cpha_temp), .o_lsb_first(lsb_first_temp), .o_nbits(nbits_temp));
  sclk_gen   u_sclk_gen   (.i_clk(i_clk), .i_rst(i_rst), .i_cpol(cpol_temp), .i_cpha(cpha_temp), .i_pstate(p_state_temp), .o_sclk(o_sclk));
  tx_reg     u_tx_reg     (.i_clk(i_clk), .i_rst(i_rst), .i_din(i_din), .i_shift_en(shift_en_temp), .i_lsb_first(i_lsb_first), .i_nbits(i_nbits), .i_load(load_temp), .o_mosi(o_mosi));
  rx_reg     u_rx_reg     (.i_clk(i_clk), .i_rst(i_rst), .i_clr(load_temp), .i_sample_en(sample_en_temp), .i_miso(i_miso), .i_lsb_first(lsb_first_temp), .i_nbits(nbits_temp), .o_dout(o_dout));
//*************************************************//

endmodule