module slave_fsm (
  input  logic       i_clk,
  input  logic       i_rst,
  input  logic       i_cpol,
  input  logic       i_cpha,
  input  logic       i_sclk,        // tho tu master
  input  logic       i_ss_n,        // tho tu master
  input  logic [5:0] i_nbits,       // so bit - 1
  output logic       o_load,        // nap TX, cung la tx_req
  output logic       o_shift_en,
  output logic       o_tx_used,     // sample bit dau cua word
  output logic       o_sample_en,
  output logic       o_rx_valid,
  output logic       o_busy,
  output logic       o_miso_oe,
  output logic       o_frame_err
);

// Bang chan tri FSM
//   Ma hoa trang thai (Q1 Q0) = (sel_prev, state):
//     00: idle   | 10: p0    | 11: p1    (01 khong xay ra)
//   Ghi chu cot: S    = sel_s (1 = ss_n da dong bo dang thap)
//                Samp = canh lay mau, Drv = canh day bit (theo i_cpol, i_cpha)
//                Z    = 1 khi bit_cnt = 0
//
//   Q1 Q0 | S | Samp | Drv | Z || Q1+ Q0+ | Chuyen
//   ------+---+------+-----+---++---------+----------------------------------
//   0  0  | 0 |  x   |  x  | x ||  0   0  | idle -> idle
//   0  0  | 1 |  x   |  x  | x ||  1   0  | idle -> p0   (load)
//   1  0  | 1 |  0   |  x  | x ||  1   0  | p0   -> p0
//   1  0  | 1 |  1   |  x  | x ||  1   1  | p0   -> p1   (sample)
//   1  1  | 1 |  x   |  0  | x ||  1   1  | p1   -> p1
//   1  1  | 1 |  x   |  1  | 0 ||  1   0  | p1   -> p0   (shift)
//   1  1  | 1 |  x   |  1  | 1 ||  1   0  | p1   -> p0   (du bit: load word ke)
//   1  x  | 0 |  x   |  x  | 1 ||  0   0  | p0/p1 -> idle
//   1  x  | 0 |  x   |  x  | 0 ||  0   0  | p0/p1 -> idle (frame_err)
//
// Phuong trinh (Q' la ~Q):
//   Q1+ = S
//   Q0+ = S.(Q1.Q0'.Samp + Q1.Q0.Drv')

//*******************Declaration*******************//
  wire       sclk_meta, sclk_s, sclk_prev;
  wire       sel_meta, sel_s, sel_prev;   // sel = ~ss_n (reset = 0 la khong chon)
  wire       rise, fall;
  wire       sel_start, sel_end;
  wire       lead_fall;
  wire       samp, drv;
  wire       word_end;
  wire       state, next_state;        // [0]: 0 = p0, 1 = p1 (idle khi sel_prev = 0)
  wire       is_p0, is_p1;
  wire [5:0] bit_cnt;
//*************************************************//

//*******************Combinational Logic*************//
  // Do canh
  assign rise      =  sclk_s & ~sclk_prev;
  assign fall      = ~sclk_s &  sclk_prev;
  assign sel_start =  sel_s & ~sel_prev;         // ss_n vua xuong
  assign sel_end   = ~sel_s &  sel_prev;         // ss_n vua len
  // Chon canh theo mode
  assign lead_fall = i_cpol ^ i_cpha;            // 1: lay mau o canh xuong
  assign samp      = lead_fall ? fall : rise;
  assign drv       = lead_fall ? rise : fall;

  // Giai ma trang thai: idle khi sel_prev = 0
  assign is_p0   =  sel_prev & ~state;           // cho canh lay mau
  assign is_p1   =  sel_prev &  state;           // cho canh day bit

  // Trang thai ke tiep
  assign next_state = sel_s & ((is_p0 & samp) | (is_p1 & ~drv));

  // Dieu khien
  assign o_sample_en = sel_s & is_p0 & samp;
  assign word_end    = o_sample_en & ~|(bit_cnt ^ i_nbits);              // mau bit cuoi
  assign o_load      = sel_start | (sel_s & is_p1 & drv & ~|bit_cnt);    // cnt quay ve 0: bat dau word ke
  assign o_tx_used   = o_sample_en & ~|bit_cnt;                          // master da bat dau lay word
  assign o_shift_en  = sel_s & is_p1 & drv & (|bit_cnt);
  assign o_frame_err = sel_end & (|bit_cnt);                  // ss_n len khi word dang do
  assign o_busy      = sel_s;
  assign o_miso_oe   = sel_s;
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  // Dong bo 2 FF + 1 FF giu gia tri truoc
  d_ff #(.WIDTH(1)) u_sclk_meta (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(i_sclk),    .o_q(sclk_meta));
  d_ff #(.WIDTH(1)) u_sclk_sync (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(sclk_meta), .o_q(sclk_s));
  d_ff #(.WIDTH(1)) u_sclk_prev (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(sclk_s),    .o_q(sclk_prev));
  d_ff #(.WIDTH(1)) u_sel_meta  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(~i_ss_n),   .o_q(sel_meta));
  d_ff #(.WIDTH(1)) u_sel_sync  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(sel_meta),  .o_q(sel_s));
  d_ff #(.WIDTH(1)) u_sel_prev  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(sel_s),     .o_q(sel_prev));

  d_ff #(.WIDTH(1)) u_state  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(next_state), .o_q(state));
  counter_nbits #(.WIDTH(6)) u_bit_cnt (.i_clk(i_clk), .i_rst(i_rst), .i_clr(~sel_s | word_end), .i_en(o_sample_en), .o_count(bit_cnt));
  d_ff #(.WIDTH(1)) u_rx_valid  (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0), .i_en(1'b1), .i_d(word_end), .o_q(o_rx_valid)); // tre 1 clk cho rx_reg chot xong
//*************************************************//

endmodule