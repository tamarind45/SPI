module master_fsm (
  input  logic        i_clk,
  input  logic        i_rst,
  input  logic        i_start,
  input  logic        i_cont,
  input  logic        i_cpol,
  input  logic        i_cpha,
  input  logic        i_lsb_first,
  input  logic [15:0] i_counter,
  input  logic [15:0] i_ss_setup,
  input  logic [15:0] i_ss_hold,
  input  logic [15:0] i_ss_turn,
  input  logic [15:0] i_dvsr,
  input  logic [5:0]  i_nbits,       // i_nbits = N - 1 (0: 1 bit ... 63: 64 bits)
  input  logic [1:0]  i_slave_sel,
  output logic        o_done_tick,
  output logic [3:0]  o_ss_n,
  output logic        o_ready,
  output logic        o_shift_en,
  output logic        o_sample_en,
  output logic        o_clr,
  output logic [1:0]  o_p_state,
  output logic        o_load,
  output logic        o_cpol,
  output logic        o_cpha,
  output logic        o_lsb_first,
  output logic [5:0]  o_nbits
);

// Bang chan tri FSM
//   Ma hoa trang thai (Q2 Q1 Q0):
//     000: idle   | 001: setup | 010: p0
//     011: p1     | 100: hold  | 101: turn
//   Ghi chu cot ss_n: 1 = tat ca o_ss_n = 1 (ss_any = 0)
//                     0 = dang chon 1 slave (ss_any = 1)
//
//   Q2 Q1 Q0 | ss_n | Start | Cont | S | H | T | C | N || Q2+ Q1+ Q0+ | Chuyen
//   ---------+------+-------+------+---+---+---+---+---++-------------+----------------------
//   0  0  0  |  1   |   0   |  x   | x | x | x | x | x ||  0   0   0  | idle  -> idle
//   0  0  0  |  1   |   1   |  x   | x | x | x | x | x ||  0   0   1  | idle  -> setup
//   0  0  0  |  0   |   0   |  x   | x | x | x | x | x ||  0   0   0  | idle  -> idle (giu ss_n=0)
//   0  0  0  |  0   |   1   |  x   | x | x | x | x | x ||  0   1   0  | idle  -> p0   (bo qua setup)
//   0  0  1  |  x   |   x   |  x   | 0 | x | x | x | x ||  0   0   1  | setup -> setup
//   0  0  1  |  x   |   x   |  x   | 1 | x | x | x | x ||  0   1   0  | setup -> p0
//   0  1  0  |  x   |   x   |  x   | x | x | x | 0 | x ||  0   1   0  | p0    -> p0
//   0  1  0  |  x   |   x   |  x   | x | x | x | 1 | x ||  0   1   1  | p0    -> p1
//   0  1  1  |  x   |   x   |  x   | x | x | x | 0 | x ||  0   1   1  | p1    -> p1
//   0  1  1  |  x   |   x   |  x   | x | x | x | 1 | 0 ||  0   1   0  | p1    -> p0   (chua du bit)
//   0  1  1  |  x   |   x   |  0   | x | x | x | 1 | 1 ||  1   0   0  | p1    -> hold (het, khong cont)
//   0  1  1  |  x   |   x   |  1   | x | x | x | 1 | 1 ||  0   0   0  | p1    -> idle (het, giu ss_n=0)
//   1  0  0  |  x   |   x   |  x   | x | 0 | x | x | x ||  1   0   0  | hold  -> hold
//   1  0  0  |  x   |   x   |  x   | x | 1 | x | x | x ||  1   0   1  | hold  -> turn
//   1  0  1  |  x   |   x   |  x   | x | x | 0 | x | x ||  1   0   1  | turn  -> turn
//   1  0  1  |  x   |   x   |  x   | x | x | 1 | x | x ||  0   0   0  | turn  -> idle
//   1  1  0  |  x   |   x   |  x   | x | x | x | x | x ||  0   0   0  | khong dung -> ve idle
//   1  1  1  |  x   |   x   |  x   | x | x | x | x | x ||  0   0   0  | khong dung -> ve idle
//
// Phuong trinh (Q' la ~Q):
//   Q2+ = Q2'.Q1.Q0.Cont'.C.N + Q2.Q1'.Q0' + Q2.Q1'.Q0.T'
//   Q1+ = Q2'.Q1'.Q0'.ss_any.Start + Q2'.Q1'.Q0.S + Q2'.Q1.Q0' + Q2'.Q1.Q0.C' + Q2'.Q1.Q0.C.N'
//   Q0+ = Q2'.Q1'.Q0'.ss_any'.Start + Q2'.Q1'.Q0.S' + Q2'.Q1.Q0'.C + Q2'.Q1.Q0.C' + Q2.Q1'.Q0'.H + Q2.Q1'.Q0.T'

//*******************Declaration*******************//
  wire        setup;
  wire        hold;
  wire        turn;
  wire        count;
  wire        nbits;
  wire [2:0]  state;
  wire [2:0]  next_state;
  wire [5:0]  nbits_temp;
  wire [3:0]  ss_active;
  wire [3:0]  ss_temp;        // one-hot tich cuc cao (0000 = khong chon slave nao)
  wire        ss_any;         // 1 khi dang co 1 slave duoc chon (co it nhat 1 o_ss_n = 0)
  wire        n_clr;
  wire        n_en;
  wire        is_idle, is_setup, is_p0, is_p1, is_hold, is_turn;
  wire        next_is_p0, next_is_p1;
  wire [3:0]  slave_sel_temp;
  wire        temp_load;
  // Thanh ghi chot cau hinh: 1 + 1 + 1 + 1 + 6 + 16 + 16 + 16 + 16 = 74 bits
  wire [73:0] cfg_in, cfg_q;
  wire        cfg_live;
  wire        cpol_r;
  wire        cpha_r;
  wire        lsb_first_r;
  wire        cont_r;
  wire [5:0]  nbits_r;
  wire [15:0] dvsr_r;
  wire [15:0] ss_setup_r;
  wire [15:0] ss_hold_r;
  wire [15:0] ss_turn_r;
//*************************************************//

//*******************Combinational Logic*************//
  // Dong goi va giai ma thanh ghi cau hinh (chot khi o_load = 1)
  assign cfg_in = {i_cpol, i_cpha, i_lsb_first, i_cont, i_nbits, i_dvsr, i_ss_setup, i_ss_hold, i_ss_turn};
  assign {cpol_r, cpha_r, lsb_first_r, cont_r, nbits_r, dvsr_r, ss_setup_r, ss_hold_r, ss_turn_r} = cfg_q;

  // Giai ma trang thai hien tai cho gon
  assign is_idle  = ~state[2] & ~state[1] & ~state[0]; // 000
  assign is_setup = ~state[2] & ~state[1] &  state[0]; // 001
  assign is_p0    = ~state[2] &  state[1] & ~state[0]; // 010
  assign is_p1    = ~state[2] &  state[1] &  state[0]; // 011
  assign is_hold  =  state[2] & ~state[1] & ~state[0]; // 100
  assign is_turn  =  state[2] & ~state[1] &  state[0]; // 101

  // Co so sanh bo dem voi cau hinh da chot (i_nbits = N - 1: 0 -> 1 bit, ..., 63 -> 64 bits)
  assign setup = ~|(i_counter  ^ ss_setup_r);
  assign hold  = ~|(i_counter  ^ ss_hold_r);
  assign turn  = ~|(i_counter  ^ ss_turn_r);
  assign count = ~|(i_counter  ^ dvsr_r);
  assign nbits = ~|(nbits_temp ^ nbits_r);

  // Trang thai chon slave: sau reset ss_temp = 4'b0000 -> ss_any = 0, o_ss_n = 4'b1111
  assign ss_any = |ss_temp;
  assign o_ss_n = ~ss_temp;

  // Xoa counter ngoai c theo dung trang thai (khong de co state khac xoa nham)
  assign o_clr = is_idle | (is_setup & setup) | (is_p0 & count) | (is_p1 & count) | (is_hold & hold) | (is_turn & turn);

  // Cac tin hieu output theo dung spec
  assign o_ready     = is_idle;
  assign temp_load   = is_idle & i_start;      // load TX shift reg va chot cau hinh khi idle va i_start=1
  assign o_load      = temp_load;
  assign o_sample_en = is_p0 & count;          // lay mau miso o cuoi p0
  assign o_shift_en  = is_p1 & count & ~nbits; // dich TX khi het p1 va chua du bit
  assign o_done_tick = is_p1 & count &  nbits; // phat done_tick o bit cuoi (ca cont_r=0 va 1)

  // Dieu khien rieng bo dem so bit n (khong noi chung voi o_clr)
  assign n_clr = is_idle;                // xoa n ve 0 khi o idle (va luc bat dau)
  assign n_en  = is_p1 & count & ~nbits; // tang n khi het p1 va chua du so bit

  // Chot one-hot slave moi khi bat dau tu tat ca ss_n=1; giu nguyen o idle(ss_any=1)/setup/p0/p1/hold
  // (het hold hoac o turn thi ve 4'b0000 -> o_ss_n len 4'b1111)
  assign ss_active =
      ( {4{is_idle & ~ss_any & i_start}} & slave_sel_temp ) |
      ( {4{(is_idle & ss_any) | is_setup | is_p0 | is_p1 | (is_hold & ~hold)}} & ss_temp );

  // next_state[2] = 1 khi trang thai ke tiep la hold (100) hoac turn (101)
  assign next_state[2] =
      ( is_p1   & ~cont_r & count & nbits ) | // p1 -> hold: dem xong (C=1), du bit (N=1) va khong tiep tuc (Cont=0)
      ( is_hold                           ) | // hold -> hold/turn: bat ke H=0 hay 1 deu co bit[2]=1
      ( is_turn & ~turn                   ) ; // turn -> turn: chua dem xong turn (T=0)

  // next_state[1] = 1 khi trang thai ke tiep la p0 (010) hoac p1 (011)
  assign next_state[1] =
      ( is_idle  &  ss_any & i_start      ) | // idle -> p0: dang chon slave (co ss_n=0) va co i_start=1 (bo qua setup)
      ( is_setup &  setup                 ) | // setup -> p0: dem xong setup (S=1)
      ( is_p0                             ) | // p0 -> p0/p1: bat ke C=0 hay 1 deu co bit[1]=1
      ( is_p1    & ~count                 ) | // p1 -> p1: chua dem xong p1 (C=0)
      ( is_p1    &  count  & ~nbits       ) ; // p1 -> p0: dem xong (C=1) va chua du bit (N=0)

  // next_state[0] = 1 khi trang thai ke tiep la setup (001), p1 (011) hoac turn (101)
  assign next_state[0] =
      ( is_idle  & ~ss_any & i_start      ) | // idle -> setup: chua chon slave (tat ca ss_n=1) va co i_start=1
      ( is_setup & ~setup                 ) | // setup -> setup: chua dem xong setup (S=0)
      ( is_p0    &  count                 ) | // p0 -> p1: dem xong p0 (C=1)
      ( is_p1    & ~count                 ) | // p1 -> p1: chua dem xong p1 (C=0)
      ( is_hold  &  hold                  ) | // hold -> turn: dem xong hold (H=1)
      ( is_turn  & ~turn                  ) ; // turn -> turn: chua dem xong turn (T=0)

  // Look-ahead tu next_state cho khoi tao SCLK tranh tre 1 chu ky va glitch
  assign next_is_p0  = ~next_state[2] & next_state[1] & ~next_state[0]; // sap vao p0 (010)
  assign next_is_p1  = ~next_state[2] & next_state[1] &  next_state[0]; // sap vao p1 (011)
  assign o_p_state   = {next_is_p1, next_is_p0}; // 01: p0, 10: p1, 00: cac trang thai khac

  // cpol=1 co muc ranh la 1, nhung sau reset u_cfg va o_sclk deu = 0;
	// bypass u_cfg khi idle & (~ss_any | i_start) de o_sclk kip len 1 luc ranh, tranh canh clock gia khi keo ss_n xuong (mode 2/3)
	// luu y: o_sclk van qua d_ff u_sclk nen can it nhat 1 clk nghi (i_start=0) sau reset hoac doi i_cpol
	assign cfg_live = is_idle & (~ss_any | i_start);
  assign o_cpol = cfg_live ? i_cpol : cpol_r;
	assign o_cpha = cfg_live ? i_cpha : cpha_r;
  assign o_lsb_first = lsb_first_r;
  assign o_nbits     = nbits_r;
//*************************************************//

//*******************Sequential Logic****************//

//*************************************************//

//*******************Module**************************//
  d_ff #(.WIDTH(3))          u_state     (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0),  .i_en(1'b1),   .i_d(next_state), .o_q(state));
  d_ff #(.WIDTH(4))          u_ss        (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0),  .i_en(1'b1),   .i_d(ss_active),  .o_q(ss_temp));
  d_ff #(.WIDTH(74))         u_cfg       (.i_clk(i_clk), .i_rst(i_rst), .i_clr(1'b0),  .i_en(o_load), .i_d(cfg_in),     .o_q(cfg_q));
  counter_nbits #(.WIDTH(6)) u_nbits     (.i_clk(i_clk), .i_rst(i_rst), .i_clr(n_clr), .i_en(n_en),   .o_count(nbits_temp));
  Decoder2to4                u_slave_sel (.d_i(i_slave_sel), .y_o(slave_sel_temp));
//*************************************************//

endmodule