`timescale 1ns/1ps
//============================================================================//
// tb_spi : testbench tu kiem tra cho module spi (1 master + 4 slave)
//   - Random: cpol/cpha/lsb_first/nbits/dvsr/ss_setup/hold/turn/slave/cont/data
//   - Scoreboard: master RX = TX slave (hoac default khi underrun)
//                 slave  RX = TX master
//   - Pin monitor doc lap voi DUT: giai ma sclk/mosi/miso/ss_n, do timing
//   - Directed: overrun, underrun, FIFO full, reset giua chung, quet dvsr nho
//   Chay:  ./Vtb_spi +seed=N +rounds=M
//============================================================================//
module tb_spi #(parameter bit STANDALONE = 1);   // tb_all dat = 0
  bit tb_done = 0;   // tb_all doc co nay

  //==================== CLOCK / RESET ====================//
  logic clk = 1'b0;
  logic rst = 1'b1;
  always #5 clk = ~clk;

  //==================== DUT SIGNALS ====================//
  logic        cpol = 0, cpha = 0, lsb = 0;
  logic [5:0]  nbits = 6'd7;
  logic [15:0] dvsr = 16'd8, ss_setup = 16'd2, ss_hold = 16'd2, ss_turn = 16'd2;

  logic        m_wr = 0;
  logic [63:0] m_wr_data = '0;
  logic [1:0]  m_wr_sel = '0;
  logic        m_wr_cont = 0;
  wire         m_tx_full;
  logic        m_rd = 0;
  wire  [63:0] m_rd_data;
  wire         m_rx_empty, m_busy, m_overrun;
  logic        m_clr = 0;

  logic [3:0][63:0] s_def     = '0;
  logic [3:0]       s_wr      = '0;
  logic [3:0][63:0] s_wr_data = '0;
  wire  [3:0]       s_tx_full;
  logic [3:0]       s_rd      = '0;
  wire  [3:0][63:0] s_rd_data;
  wire  [3:0]       s_rx_empty, s_busy, s_rx_ovr, s_tx_und, s_ferr;
  logic [3:0]       s_clr     = '0;

  spi dut (
    .i_clk(clk), .i_rst(rst),
    .i_cpol(cpol), .i_cpha(cpha), .i_lsb_first(lsb), .i_nbits(nbits),
    .i_dvsr(dvsr), .i_ss_setup(ss_setup), .i_ss_hold(ss_hold), .i_ss_turn(ss_turn),
    .i_m_wr(m_wr), .i_m_wr_data(m_wr_data), .i_m_wr_sel(m_wr_sel), .i_m_wr_cont(m_wr_cont),
    .o_m_tx_full(m_tx_full), .i_m_rd(m_rd), .o_m_rd_data(m_rd_data), .o_m_rx_empty(m_rx_empty),
    .o_m_busy(m_busy), .o_m_overrun(m_overrun), .i_m_clr_flags(m_clr),
    .i_s_default_tx(s_def), .i_s_wr(s_wr), .i_s_wr_data(s_wr_data), .o_s_tx_full(s_tx_full),
    .i_s_rd(s_rd), .o_s_rd_data(s_rd_data), .o_s_rx_empty(s_rx_empty), .o_s_busy(s_busy),
    .o_s_rx_overrun(s_rx_ovr), .o_s_tx_underrun(s_tx_und), .o_s_frame_err(s_ferr),
    .i_s_clr_flags(s_clr)
  );

  //==================== BOOKKEEPING ====================//
  int  errors       = 0;
  int  sweep_errors = 0;
  bit  sweep_mode   = 0;
  int  cyc          = 0;
  int  words_done   = 0;
  int  seed;
  int  n_rounds;

  always @(posedge clk) cyc <= cyc + 1;

  function automatic void err(input string msg);
    if (sweep_mode) sweep_errors++;
    else begin
      errors++;
      if (errors <= 40) $display("[%0t] ERROR: %s", $time, msg);
    end
  endfunction

  function automatic logic [63:0] mask_n(input logic [5:0] nb);
    mask_n = (nb == 6'd63) ? 64'hFFFF_FFFF_FFFF_FFFF : ((64'd1 << (nb + 7'd1)) - 64'd1);
  endfunction

  function automatic logic [63:0] rnd64();
    rnd64 = {$urandom, $urandom};
  endfunction

  task automatic tick(input int n = 1);
    repeat (n) @(posedge clk);
    #1;
  endtask

  //==================== EXPECTED QUEUES ====================//
  logic [63:0] q_m_rx [$];        // master RX mong doi
  logic [63:0] q_s_rx0 [$], q_s_rx1 [$], q_s_rx2 [$], q_s_rx3 [$];      // slave RX
  logic [63:0] q_pm0 [$], q_pm1 [$], q_pm2 [$], q_pm3 [$];              // pin mosi
  logic [63:0] q_pin_miso [$];                                          // pin miso
  bit          m_drain_en = 1;
  bit  [3:0]   s_drain_en = 4'hF;

  function automatic int q_s_size(input int i);
    case (i) 0: return q_s_rx0.size(); 1: return q_s_rx1.size();
             2: return q_s_rx2.size(); default: return q_s_rx3.size(); endcase
  endfunction

  task automatic q_s_push(input int i, input logic [63:0] d);
    case (i) 0: q_s_rx0.push_back(d); 1: q_s_rx1.push_back(d);
             2: q_s_rx2.push_back(d); default: q_s_rx3.push_back(d); endcase
  endtask
  task automatic q_pm_push(input int i, input logic [63:0] d);
    case (i) 0: q_pm0.push_back(d); 1: q_pm1.push_back(d);
             2: q_pm2.push_back(d); default: q_pm3.push_back(d); endcase
  endtask
  function automatic logic [63:0] q_s_pop(input int i);
    logic [63:0] d;
    d = 64'hDEAD_DEAD_DEAD_DEAD;
    case (i)
      0: if (q_s_rx0.size()) d = q_s_rx0.pop_front();
      1: if (q_s_rx1.size()) d = q_s_rx1.pop_front();
      2: if (q_s_rx2.size()) d = q_s_rx2.pop_front();
      default: if (q_s_rx3.size()) d = q_s_rx3.pop_front();
    endcase
    return d;
  endfunction
  function automatic logic [63:0] q_pm_pop(input int i);
    logic [63:0] d;
    d = 64'hDEAD_DEAD_DEAD_DEAD;
    case (i)
      0: if (q_pm0.size()) d = q_pm0.pop_front();
      1: if (q_pm1.size()) d = q_pm1.pop_front();
      2: if (q_pm2.size()) d = q_pm2.pop_front();
      default: if (q_pm3.size()) d = q_pm3.pop_front();
    endcase
    return d;
  endfunction
  function automatic int q_pm_size(input int i);
    case (i) 0: return q_pm0.size(); 1: return q_pm1.size();
             2: return q_pm2.size(); default: return q_pm3.size(); endcase
  endfunction

  task automatic clear_queues();
    q_m_rx.delete(); q_pin_miso.delete();
    q_s_rx0.delete(); q_s_rx1.delete(); q_s_rx2.delete(); q_s_rx3.delete();
    q_pm0.delete(); q_pm1.delete(); q_pm2.delete(); q_pm3.delete();
  endtask

  //==================== RX DRAIN MONITORS ====================//
  // Doc RX FIFO khi khong rong (cong thoi gian ngau nhien), so voi ky vong
  always @(posedge clk) begin
    m_rd <= 1'b0;
    if (!rst && m_drain_en && !m_rd && !m_rx_empty && ($urandom % 3 == 0)) begin
      logic [63:0] e;
      if (q_m_rx.size() == 0) err("master RX: nhan word ngoai ky vong");
      else begin
        e = q_m_rx.pop_front();
        if (m_rd_data !== e) err($sformatf("master RX sai: got %h exp %h", m_rd_data, e));
        words_done++;
      end
      m_rd <= 1'b1;
    end
  end

  generate
    for (genvar gi = 0; gi < 4; gi++) begin : g_drain
      always @(posedge clk) begin
        s_rd[gi] <= 1'b0;
        if (!rst && s_drain_en[gi] && !s_rd[gi] && !s_rx_empty[gi] && ($urandom % 3 == 0)) begin
          logic [63:0] e;
          if (q_s_size(gi) == 0) err($sformatf("slave %0d RX: nhan word ngoai ky vong", gi));
          else begin
            e = q_s_pop(gi);
            if (s_rd_data[gi] !== e) err($sformatf("slave %0d RX sai: got %h exp %h", gi, s_rd_data[gi], e));
          end
          s_rd[gi] <= 1'b1;
        end
      end
    end
  endgenerate

  //==================== PIN MONITOR (doc lap DUT) ====================//
  // Quan sat truc tiep day SPI: sclk, mosi, miso, ss_n
  logic        pm_sclk_d = 0;
  logic [3:0]  pm_ss_d   = 4'hF;
  int          pm_edge_idx, pm_bit_idx, pm_sel;
  int          pm_t_ssfall, pm_t_last_edge, pm_t_ssrise = -1000;
  int          pm_t_sclk_chg;
  logic [63:0] pm_mosi_w, pm_miso_w;
  int          pm_cnt_setup_bad = 0, pm_cnt_hold_bad = 0, pm_cnt_glitch0 = 0;
  int          pm_edges_total = 0;
  bit          pm_en = 1;

  always @(posedge clk) begin
    if (rst) begin
      pm_sclk_d <= 0; pm_ss_d <= 4'hF; pm_edge_idx = 0; pm_bit_idx = 0;
    end else if (pm_en) begin
      logic        sc, mo, mi;
      logic [3:0]  ss;
      logic        sel_now, sel_prev;
      int          n, half;
      logic        is_samp, rising;
      sc = dut.sclk; mo = dut.mosi; mi = dut.miso; ss = dut.ss_n;
      sel_now  = ~&ss;
      sel_prev = ~&pm_ss_d;
      n        = nbits + 1;
      half     = dvsr + 1;

      if ($countones(~ss) > 1) err("ss_n khong one-hot (>1 slave cung duoc chon)");
      if (sc !== pm_sclk_d) pm_t_sclk_chg = cyc;

      // --- ss_n xuong ---
      if (sel_now && !sel_prev) begin
        pm_t_ssfall = cyc; pm_edge_idx = 0; pm_bit_idx = 0;
        pm_mosi_w = '0; pm_miso_w = '0; pm_t_last_edge = cyc;
        pm_sel = 0;
        for (int k = 0; k < 4; k++) if (!ss[k]) pm_sel = k;
        if (sc !== cpol) err($sformatf("ss_n xuong nhung sclk=%b != cpol=%b", sc, cpol));
        if (sc !== pm_sclk_d) pm_cnt_glitch0++;   // sclk vua doi cung chu ky voi ss_n xuong
        if ((cyc - pm_t_ssrise) < (ss_turn + 2) && pm_t_ssrise > 0)
          err($sformatf("turn qua ngan: %0d < %0d", cyc - pm_t_ssrise, ss_turn + 2));
      end
      // --- canh sclk khi dang chon slave ---
      else if (sel_now && sel_prev && (sc !== pm_sclk_d)) begin
        rising = sc;
        pm_edge_idx++; pm_edges_total++;
        if (pm_edge_idx == 1) begin
          int exp_setup;
          exp_setup = cpha ? (ss_setup + 1) : (ss_setup + 1 + half);
          if ((cyc - pm_t_ssfall) != exp_setup) begin
            pm_cnt_setup_bad++;
            err($sformatf("setup: do %0d clk, ky vong %0d", cyc - pm_t_ssfall, exp_setup));
          end
        end else if (((pm_edge_idx - 1) % (2 * n)) != 0) begin
          if ((cyc - pm_t_last_edge) != half)
            err($sformatf("nua chu ky sclk = %0d, ky vong %0d", cyc - pm_t_last_edge, half));
        end
        pm_t_last_edge = cyc;
        is_samp = (cpol ^ cpha) ? !rising : rising;
        if (is_samp) begin
          if (lsb) begin
            pm_mosi_w[pm_bit_idx] = mo;
            pm_miso_w[pm_bit_idx] = mi;
          end else begin
            pm_mosi_w = {pm_mosi_w[62:0], mo};
            pm_miso_w = {pm_miso_w[62:0], mi};
          end
          pm_bit_idx++;
          if (pm_bit_idx == n) begin
            logic [63:0] em, ei;
            em = q_pm_pop(pm_sel);
            if (pm_mosi_w !== em) err($sformatf("PIN mosi (slave %0d) sai: got %h exp %h", pm_sel, pm_mosi_w, em));
            if (q_pin_miso.size() == 0) err("PIN miso: word ngoai ky vong");
            else begin
              ei = q_pin_miso.pop_front();
              if (pm_miso_w !== ei) err($sformatf("PIN miso sai: got %h exp %h", pm_miso_w, ei));
            end
            pm_bit_idx = 0; pm_mosi_w = '0; pm_miso_w = '0;
          end
        end
      end
      // --- ss_n len ---
      if (!sel_now && sel_prev) begin
        int exp_hold;
        if (sc !== cpol) err($sformatf("ss_n len nhung sclk=%b != cpol=%b", sc, cpol));
        if (pm_bit_idx != 0) err("ss_n len giua word (bit_idx != 0)");
        if ((pm_edge_idx % (2 * n)) != 0 || pm_edge_idx == 0)
          err($sformatf("so canh sclk = %0d, khong la boi cua %0d", pm_edge_idx, 2 * n));
        exp_hold = cpha ? (half + ss_hold + 1) : (ss_hold + 1);
        if ((cyc - pm_t_last_edge) != exp_hold) begin
          pm_cnt_hold_bad++;
          err($sformatf("hold: do %0d clk, ky vong %0d", cyc - pm_t_last_edge, exp_hold));
        end
        pm_t_ssrise = cyc;
      end
      pm_sclk_d <= sc;
      pm_ss_d   <= ss;
    end
  end

  //==================== HOST TASKS ====================//
  task automatic m_push(input logic [1:0] sel, input logic cont, input logic [63:0] d);
    while (m_tx_full) tick();
    m_wr = 1; m_wr_data = d; m_wr_sel = sel; m_wr_cont = cont;
    tick();
    m_wr = 0;
  endtask

  task automatic s_push(input int i, input logic [63:0] d);
    while (s_tx_full[i]) tick();
    // gan hang so (khong dung chi so bien) de Verilator lan truyen dung
    case (i)
      0: begin s_wr_data[0] = d; s_wr = 4'b0001; end
      1: begin s_wr_data[1] = d; s_wr = 4'b0010; end
      2: begin s_wr_data[2] = d; s_wr = 4'b0100; end
      default: begin s_wr_data[3] = d; s_wr = 4'b1000; end
    endcase
    tick();
    s_wr = 4'b0000;
  endtask

  task automatic clr_flags();
    m_clr = 1; s_clr = 4'hF;
    tick();
    m_clr = 0; s_clr = 4'h0;
    tick();
  endtask

  function automatic bit all_idle();
    return (!m_busy) && (s_busy == 4'h0) && (&dut.ss_n) &&
           (q_m_rx.size() == 0) && (q_s_rx0.size() == 0) && (q_s_rx1.size() == 0) &&
           (q_s_rx2.size() == 0) && (q_s_rx3.size() == 0) && (q_pin_miso.size() == 0) &&
           (q_pm0.size() == 0) && (q_pm1.size() == 0) && (q_pm2.size() == 0) && (q_pm3.size() == 0);
  endfunction

  task automatic wait_done(input int limit, input string tag);
    int t = 0;
    while (!all_idle() && t <= limit) begin
      tick(); t++;
    end
    if (t > limit)
      err($sformatf("%s: TIMEOUT sau %0d clk (hang?) m_busy=%b s_busy=%b ss_n=%b q_m_rx=%0d q_pin_miso=%0d",
                    tag, limit, m_busy, s_busy, dut.ss_n, q_m_rx.size(), q_pin_miso.size()));
    tick(30);
  endtask

  task automatic wait_quiet();   // cho tat ca ve idle, khong can queue rong
    int t = 0;
    while ((m_busy || s_busy != 0 || !(&dut.ss_n)) && t <= 200000) begin
      tick(); t++;
    end
    if (t > 200000) err("wait_quiet timeout");
    tick(10);
  endtask

  //==================== 1 ROUND NGAU NHIEN ====================//
  task automatic do_round(input int rid, input bit big_dvsr_ok);
    int          nb_bursts, cfg_gap;
    int          cnt [4];
    int          pre [4];
    int          seen[4];
    int          n_words;
    int          r;
    logic [1:0]  t_sel  [$];
    logic        t_cont [$];
    logic [63:0] t_data [$];
    logic [63:0] t_sdat [$];
    bit          t_has  [$];
    logic [63:0] e_s, e_m;
    logic [3:0]  exp_und;
    int          gap;
    int          limit;
    int          total_push_gap;

    t_sel.delete(); t_cont.delete(); t_data.delete(); t_sdat.delete(); t_has.delete();
    for (int i = 0; i < 4; i++) begin cnt[i] = 0; pre[i] = 0; seen[i] = 0; end

    // ---- chon cau hinh ----
    wait_quiet();
    clr_flags();
    r = $urandom_range(0, 99);
    lsb = $urandom_range(0, 1);
    // nbits: uu tien cac gia tri bien
    case ($urandom_range(0, 9))
      0: nbits = 6'd0;
      1: nbits = 6'd63;
      2: nbits = 6'd7;
      3: nbits = 6'd15;
      4: nbits = 6'd31;
      default: nbits = $urandom_range(0, 63);
    endcase
    if (r < 70)      dvsr = $urandom_range(5, 9);
    else if (r < 90) dvsr = $urandom_range(10, 40);
    else begin
      dvsr = $urandom_range(41, 250);
      if (!big_dvsr_ok || nbits > 15) nbits = $urandom_range(0, 7);
    end
    ss_setup = ($urandom_range(0, 9) == 0) ? $urandom_range(6, 40) : $urandom_range(0, 5);
    ss_hold  = ($urandom_range(0, 9) == 0) ? $urandom_range(6, 40) : $urandom_range(0, 5);
    ss_turn  = ($urandom_range(0, 9) == 0) ? $urandom_range(6, 40) : $urandom_range(0, 5);
    cpol = $urandom_range(0, 1);
    cpha = $urandom_range(0, 1);
    for (int i = 0; i < 4; i++) s_def[i] = rnd64();
    cfg_gap = $urandom_range(0, 3);   // 0: doi cau hinh ngay sat luc push (kho nhat)
    tick(cfg_gap);

    // ---- lap danh sach giao dich ----
    nb_bursts = $urandom_range(1, 3);
    for (int b = 0; b < nb_bursts; b++) begin
      int sel, len;
      sel = $urandom_range(0, 3);
      len = $urandom_range(1, 3);
      if (cnt[sel] + len > 4) len = 4 - cnt[sel];
      for (int w = 0; w < len; w++) begin
        t_sel.push_back(sel[1:0]);
        t_cont.push_back(w != len - 1);
        t_data.push_back(rnd64());
        cnt[sel]++;
      end
    end
    n_words = t_sel.size();

    // underrun o duoi moi slave: preload chi pre[i] word dau
    exp_und = 4'h0;
    for (int i = 0; i < 4; i++) begin
      int u;
      u = (cnt[i] > 0 && $urandom_range(0, 4) == 0) ? $urandom_range(1, cnt[i]) : 0;
      pre[i] = cnt[i] - u;
      if (u > 0) exp_und[i] = 1'b1;
    end

    if ($test$plusargs("verbose")) begin
      $display("[round %0d] cpol=%b cpha=%b lsb=%b nbits=%0d dvsr=%0d setup/hold/turn=%0d/%0d/%0d gap=%0d words=%0d",
               rid, cpol, cpha, lsb, nbits, dvsr, ss_setup, ss_hold, ss_turn, cfg_gap, t_sel.size());
    end
    // ---- tinh ky vong + preload slave ----
    for (int k = 0; k < n_words; k++) begin
      int s;
      bit has;
      s = t_sel[k];
      has = (seen[s] < pre[s]);
      seen[s]++;
      t_has.push_back(has);
      t_sdat.push_back(rnd64());
    end
    for (int i = 0; i < 4; i++) begin
      int c = 0;
      for (int k = 0; k < n_words; k++) begin
        if (t_sel[k] == i && t_has[k]) begin
          s_push(i, t_sdat[k]);
          c++;
        end
      end
    end
    for (int k = 0; k < n_words; k++) begin
      if ($test$plusargs("verbose"))
        $display("   word %0d: sel=%0d cont=%b has=%b data=%h sdat=%h def=%h", k, t_sel[k], t_cont[k], t_has[k], t_data[k], t_sdat[k], s_def[t_sel[k]]);
      e_s = t_has[k] ? t_sdat[k] : s_def[t_sel[k]];
      e_m = t_data[k];
      q_m_rx.push_back(e_s & mask_n(nbits));
      q_pin_miso.push_back(e_s & mask_n(nbits));
      q_s_push(t_sel[k], e_m & mask_n(nbits));
      q_pm_push(t_sel[k], e_m & mask_n(nbits));
    end

    // ---- day vao master TX FIFO (co khoang nghi ngau nhien) ----
    total_push_gap = 0;
    for (int k = 0; k < n_words; k++) begin
      gap = ($urandom_range(0, 4) == 0) ? $urandom_range(10, 300) : $urandom_range(0, 2);
      total_push_gap += gap;
      tick(gap);
      m_push(t_sel[k], t_cont[k], t_data[k]);
    end

    limit = 3 * (n_words * ((nbits + 1) * 2 * (dvsr + 1) + ss_setup + ss_hold + ss_turn + 200) + total_push_gap + 2000);
    wait_done(limit, $sformatf("round %0d", rid));

    // ---- kiem tra co ----
    if (m_overrun !== 1'b0)  err($sformatf("round %0d: master overrun khong mong doi", rid));
    for (int i = 0; i < 4; i++) begin
      if (s_rx_ovr[i] !== 1'b0) err($sformatf("round %0d: slave %0d rx_overrun khong mong doi", rid, i));
      if (s_ferr[i]   !== 1'b0) err($sformatf("round %0d: slave %0d frame_err khong mong doi", rid, i));
      if (s_tx_und[i] !== exp_und[i])
        err($sformatf("round %0d: slave %0d tx_underrun=%b ky vong %b", rid, i, s_tx_und[i], exp_und[i]));
      if (!s_rx_empty[i]) err($sformatf("round %0d: slave %0d RX FIFO con du", rid, i));
    end
    if (!m_rx_empty) err($sformatf("round %0d: master RX FIFO con du", rid));
    // don dep neu hang de khong lan sang round sau
    clear_queues();
  endtask

  //==================== DIRECTED TESTS ====================//
  // A. Overrun + underrun: khong doc RX, gui 5 word -> RX FIFO (4) bo word thu 5
  task automatic test_overrun_real();
    logic [63:0] d [5];
    logic [63:0] sd [5];
    logic [63:0] exp_first [4];
    cpol = 1; cpha = 1; lsb = 0; nbits = 6'd15; dvsr = 6; ss_setup = 1; ss_hold = 1; ss_turn = 1;
    wait_quiet(); clr_flags();
    s_def[2] = 64'hA5A5_5A5A_1234_5678;
    m_drain_en = 0; s_drain_en = 4'h0;
    tick(3);
    for (int k = 0; k < 5; k++) begin
      d[k]  = rnd64();
      sd[k] = rnd64();
    end
    // word 0..3 co data slave, word 4 dung default -> tx_underrun
    for (int k = 0; k < 4; k++) s_push(2, sd[k]);
    for (int k = 0; k < 5; k++) begin
      logic [63:0] es;
      es = (k < 4) ? sd[k] : s_def[2];
      q_pin_miso.push_back(es & mask_n(nbits));
      q_pm_push(2, d[k] & mask_n(nbits));
    end
    for (int k = 0; k < 5; k++) m_push(2'd2, 1'b0, d[k]);
    wait_quiet();
    tick(100);
    // Kiem tra: master RX chi giu 4 word dau, overrun=1
    if (!m_overrun) err("overrun test: o_m_overrun khong len");
    if (!s_rx_ovr[2]) err("overrun test: slave2 rx_overrun khong len");
    if (!s_tx_und[2]) err("overrun test: slave2 tx_underrun khong len");
    // Bat drain: 4 word dau phai doc ra dung thu tu, word thu 5 da bi bo
    for (int k = 0; k < 4; k++) begin
      q_m_rx.push_back(sd[k] & mask_n(nbits));
      q_s_push(2, d[k] & mask_n(nbits));
    end
    m_drain_en = 1; s_drain_en = 4'h4;
    tick(300);
    if (q_m_rx.size() != 0)     err("overrun test: master RX thieu word");
    if (q_s_size(2) != 0)       err("overrun test: slave2 RX thieu word");
    if (!m_rx_empty)            err("overrun test: master RX con du word thu 5 (phai bi bo)");
    if (!s_rx_empty[2])         err("overrun test: slave2 RX con du word thu 5 (phai bi bo)");
    // xoa co
    m_clr <= 1; s_clr <= 4'hF; tick(); m_clr <= 0; s_clr <= 0; tick(2);
    if (m_overrun)   err("overrun test: clear flag khong xoa o_m_overrun");
    if (s_rx_ovr[2]) err("overrun test: clear flag khong xoa rx_overrun");
    if (s_tx_und[2]) err("overrun test: clear flag khong xoa tx_underrun");
    // don dep queue pin (slave/ master khong duoc pop boi monitor)
    q_m_rx.delete(); clear_queues();
    m_drain_en = 1; s_drain_en = 4'hF;
    // slave2 TX FIFO da bi pop 4, word 5 lay default: FIFO rong
  endtask

  // B. Kiem tra TX FIFO master day
  task automatic test_tx_full();
    int full_seen = 0;
    cpol = 0; cpha = 0; lsb = 1; nbits = 6'd7; dvsr = 6; ss_setup = 1; ss_hold = 1; ss_turn = 1;
    wait_quiet(); clr_flags();
    for (int k = 0; k < 7; k++) begin
      logic [63:0] d;
      d = rnd64();
      q_m_rx.push_back(s_def[0] & mask_n(nbits));
      q_pin_miso.push_back(s_def[0] & mask_n(nbits));
      q_pm_push(0, d & mask_n(nbits));
      q_s_push(0, d & mask_n(nbits));
      if (m_tx_full) full_seen++;
      m_push(2'd0, 1'b0, d);
    end
    wait_done(200000, "tx_full test");
    if (full_seen == 0) err("TX FIFO test: khong bao gio thay o_m_tx_full");
    // underrun flag cua slave 0 se len (default), xoa
    clr_flags();
    clear_queues();
  endtask

  // C. reset giua chung roi chay lai
  task automatic test_reset_midway();
    cpol = 0; cpha = 1; lsb = 0; nbits = 6'd31; dvsr = 7; ss_setup = 3; ss_hold = 3; ss_turn = 3;
    wait_quiet(); clr_flags();
    m_push(2'd3, 1'b1, rnd64());
    m_push(2'd3, 1'b0, rnd64());
    tick(150);               // dang giua word
    pm_en = 0;
    rst <= 1; tick(3); rst <= 0; tick(5);
    clear_queues();
    pm_en = 1;
    tick(5);
    if (m_busy !== 1'b0) err("sau reset giua chung: master van busy");
    if (s_busy !== 4'h0) err("sau reset giua chung: slave van busy");
    if (dut.ss_n !== 4'hF) err("sau reset giua chung: ss_n khong ve 1111");
    if (!m_rx_empty || s_rx_empty !== 4'hF) err("sau reset giua chung: FIFO RX khong rong");
  endtask

  // D. quet dvsr nho: chi bao cao, khong tinh vao loi chinh
  task automatic sweep_dvsr();
    int fails [2:9];
    for (int dv = 2; dv <= 9; dv++) fails[dv] = 0;
    sweep_mode = 1;
    for (int dv = 2; dv <= 9; dv++) begin
      for (int mode = 0; mode < 4; mode++) begin
        for (int rep = 0; rep < 2; rep++) begin
          logic [63:0] d, sd;
          int err_before;
          err_before = sweep_errors;
          wait_quiet(); clr_flags();
          cpol = mode[1]; cpha = mode[0]; lsb = rep[0]; nbits = 6'd15; dvsr = dv;
          ss_setup = 2; ss_hold = 2; ss_turn = 2;
          tick(4);
          d = rnd64(); sd = rnd64();
          s_push(1, sd);
          q_m_rx.push_back(sd & mask_n(nbits));
          q_pin_miso.push_back(sd & mask_n(nbits));
          q_s_push(1, d & mask_n(nbits));
          q_pm_push(1, d & mask_n(nbits));
          m_push(2'd1, 1'b0, d);
          wait_done(20000, "sweep");
          clear_queues();
          wait_quiet();
          // dua FIFO ve rong neu con word
          if (!m_rx_empty) begin m_rd <= 1; tick(); m_rd <= 0; tick(); end
          if (sweep_errors > err_before) fails[dv]++;
        end
      end
    end
    sweep_mode = 0;
    $display("---- Quet dvsr nho (8 cau hinh/gia tri: 4 mode x MSB/LSB): so cau hinh LOI ----");
    for (int dv = 2; dv <= 9; dv++)
      $display("   i_dvsr = %0d : %0d / 8 loi%s", dv, fails[dv], (fails[dv] == 0) ? "  (on)" : "");
  endtask

  //==================== MAIN ====================//
  initial begin
    if (!$value$plusargs("seed=%d", seed))     seed = 1;
    if (!$value$plusargs("rounds=%d", n_rounds)) n_rounds = 200;
    void'($urandom(seed));
    $display("tb_spi: seed=%0d rounds=%0d", seed, n_rounds);

    rst = 1; tick(5); rst = 0; tick(5);

    // ---- random ----
    for (int r = 0; r < n_rounds; r++) do_round(r, (r % 10 == 0));
    $display("random xong: %0d round, %0d word master RX kiem tra, %0d canh sclk, glitch sclk cung luc ss_n xuong: %0d",
             n_rounds, words_done, pm_edges_total, pm_cnt_glitch0);

    // ---- directed ----
    test_overrun_real();
    test_tx_full();
    test_reset_midway();
    // sau reset chay lai 20 round de chac he thong hoi phuc
    for (int r = 0; r < 20; r++) do_round(1000 + r, 0);
    if ($test$plusargs("sweep")) sweep_dvsr();

    tick(20);
    if (errors == 0) $display("=== PASS: tb_spi khong co loi (seed %0d) ===", seed);
    else             $display("=== FAIL: tb_spi co %0d loi (seed %0d) ===", errors, seed);
    tb_done = 1;
    if (STANDALONE) $finish;
  end

  // watchdog toan cuc
  initial begin
    #2_000_000_000;
    $display("=== FAIL: watchdog toan cuc ===");
    $finish;
  end

endmodule
