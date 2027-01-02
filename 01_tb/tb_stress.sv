`timescale 1ns/1ps
//============================================================================//
// tb_stress : stress test cho spi (chi dung cong ngoai + chan SPI de cham diem)
//   - Burst dai (toi 12 word), host nap nho giot -> TX FIFO can giua burst
//   - Host nap TX FIFO slave vao thoi diem bat ky (ke ca giua word)
//   - Doi dvsr/ss_setup/hold/turn lien tuc giua word (master phai dung ban chot)
//   - Reset bat dong bo o thoi diem ngau nhien roi chay lai ngay
//   Cham diem: khong mat / lap / dao thu tu word o ca hai chieu
//   Chay: ./Vtb_stress +seed=N +eps=M
//============================================================================//
module tb_stress #(parameter bit STANDALONE = 1);   // tb_all dat = 0
  bit tb_done = 0;   // tb_all doc co nay
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;

  logic        cpol = 0, cpha = 0, lsb = 0;
  logic [5:0]  nbits = 6'd15;
  logic [15:0] dvsr = 16'd5, ss_setup = 0, ss_hold = 0, ss_turn = 0;
  logic        m_wr = 0, m_cont = 0, m_rd = 0, m_clr = 0;
  logic [63:0] m_d = '0;
  logic [1:0]  m_sel = '0;
  wire         m_full, m_empty, m_busy, m_ovr;
  wire  [63:0] m_q;
  logic [3:0][63:0] s_def = '0, s_d = '0;
  logic [3:0]       s_wr = '0, s_rd = '0, s_clr = '0;
  wire  [3:0]       s_full, s_empty, s_busy, s_ovr, s_und, s_ferr;
  wire  [3:0][63:0] s_q;

  spi dut (
    .i_clk(clk), .i_rst(rst), .i_cpol(cpol), .i_cpha(cpha), .i_lsb_first(lsb), .i_nbits(nbits),
    .i_dvsr(dvsr), .i_ss_setup(ss_setup), .i_ss_hold(ss_hold), .i_ss_turn(ss_turn),
    .i_m_wr(m_wr), .i_m_wr_data(m_d), .i_m_wr_sel(m_sel), .i_m_wr_cont(m_cont), .o_m_tx_full(m_full),
    .i_m_rd(m_rd), .o_m_rd_data(m_q), .o_m_rx_empty(m_empty), .o_m_busy(m_busy), .o_m_overrun(m_ovr),
    .i_m_clr_flags(m_clr),
    .i_s_default_tx(s_def), .i_s_wr(s_wr), .i_s_wr_data(s_d), .o_s_tx_full(s_full),
    .i_s_rd(s_rd), .o_s_rd_data(s_q), .o_s_rx_empty(s_empty), .o_s_busy(s_busy),
    .o_s_rx_overrun(s_ovr), .o_s_tx_underrun(s_und), .o_s_frame_err(s_ferr), .i_s_clr_flags(s_clr));

  int errors = 0, seed, eps;
  int st_words = 0, st_def = 0, st_data = 0, st_dry = 0, st_mid_wr = 0, st_cfg = 0, st_rst = 0;
  function automatic void err(input string s);
    errors++;
    if (errors <= 30) $display("[%0t] ERROR: %s", $time, s);
  endfunction

  // scoreboard
  logic [63:0] q_stx [4][$];   // word host da nap cho slave, cho master nhan
  logic [63:0] q_srx [4][$];   // word slave phai nhan
  int          q_msel [$];     // slave cua tung word master dang cho RX
  int          tag = 1;

  function automatic logic [63:0] mask();
    mask = (nbits == 63) ? '1 : ((64'd1 << (nbits + 7'd1)) - 64'd1);
  endfunction
  function automatic logic [63:0] uniq();   // 16 bit thap la so thu tu -> khong trung
    logic [63:0] v;
    v = {$urandom, $urandom};
    v[15:0] = tag[15:0];
    tag++;
    if (tag >= 16'hFF00) tag = 1;
    return v;
  endfunction

  // dieu khien kich thich
  int  burst_left = 0, burst_sel = 0, burst_gap = 0;
  bit  gen_m = 0, gen_s = 0, churn = 0;

  // do nua chu ky sclk trong tung word
  int   cyc = 0, e_idx = 0, t_last = 0, half = 0;
  logic sc_d = 0;

  task automatic cycle();
    int i;
    @(posedge clk); #1;
    cyc++;

    // ---- monitor chan ----
    if (!rst) begin
      if ($countones(~dut.ss_n) > 1) err("ss_n khong one-hot");
      if (&dut.ss_n) begin
        if (e_idx % (2 * (nbits + 1)) != 0) err($sformatf("so canh sclk le word: %0d", e_idx));
        e_idx = 0;
      end else if (dut.sclk !== sc_d) begin
        int k;
        k = e_idx % (2 * (nbits + 1));
        if (k == 1) begin half = cyc - t_last; if (half < 6) err($sformatf("nua chu ky %0d < 6", half)); end
        else if (k > 1 && (cyc - t_last) != half) err($sformatf("sclk khong deu trong word: %0d != %0d", cyc - t_last, half));
        t_last = cyc; e_idx++;
      end
    end
    sc_d = dut.sclk;

    // ---- doc RX master ----
    if (m_rd) m_rd = 0;
    else if (!rst && !m_empty && $urandom_range(0, 1)) begin
      if (q_msel.size() == 0) err("master RX thua word");
      else begin
        int s;
        s = q_msel.pop_front();
        st_words++;
        if (m_q === (s_def[s] & mask())) st_def++;
        else if (q_stx[s].size() == 0) err($sformatf("master nhan %h khong co trong hang doi slave %0d", m_q, s));
        else begin
          logic [63:0] e;
          e = q_stx[s].pop_front();
          st_data++;
          if (m_q !== (e & mask())) err($sformatf("slave %0d -> master mat/lap word: got %h exp %h", s, m_q, e & mask()));
        end
      end
      m_rd = 1;
    end

    // ---- doc RX slave ----
    for (i = 0; i < 4; i++) begin
      if (s_rd[i]) s_rd[i] = 0;
      else if (!rst && !s_empty[i] && $urandom_range(0, 1)) begin
        if (q_srx[i].size() == 0) err($sformatf("slave %0d RX thua word", i));
        else begin
          logic [63:0] e;
          e = q_srx[i].pop_front();
          if (s_q[i] !== e) err($sformatf("master -> slave %0d sai: got %h exp %h", i, s_q[i], e));
        end
        s_rd[i] = 1;
      end
    end

    // ---- host master ----
    m_wr = 0;
    if (burst_left == 0 && gen_m && $urandom_range(0, 20) == 0) begin
      burst_left = ($urandom_range(0, 3) == 0) ? $urandom_range(5, 12) : $urandom_range(1, 4);
      burst_sel  = $urandom_range(0, 3);
    end
    if (burst_gap > 0) burst_gap--;
    else if (burst_left > 0 && !m_full && !rst) begin
      logic [63:0] d;
      d = uniq();
      m_d = d; m_sel = burst_sel; m_cont = (burst_left > 1); m_wr = 1;
      q_msel.push_back(burst_sel);
      q_srx[burst_sel].push_back(d & mask());
      burst_left--;
      // thinh thoang cho rat lau de FIFO can giua burst
      if ($urandom_range(0, 5) == 0) begin burst_gap = $urandom_range(500, 5000); if (burst_left > 0) st_dry++; end
      else burst_gap = $urandom_range(0, 3);
    end

    // ---- host slave (thoi diem bat ky) ----
    s_wr = '0;
    if (gen_s && !rst && $urandom_range(0, 60) == 0) begin
      i = ($urandom_range(0, 1) && !(&dut.ss_n)) ? burst_sel : $urandom_range(0, 3);
      if (!s_full[i]) begin
        logic [63:0] d;
        d = uniq();
        s_d = {4{d}}; s_wr = 4'b0001 << i;
        q_stx[i].push_back(d);
        if (s_busy[i]) st_mid_wr++;
      end
    end

    // ---- doi cau hinh timing giua word ----
    if (churn && $urandom_range(0, 30) == 0) begin
      dvsr     = $urandom_range(5, 20);
      ss_setup = $urandom_range(0, 12);
      ss_hold  = $urandom_range(0, 12);
      ss_turn  = $urandom_range(0, 12);
      if (m_busy) st_cfg++;
    end

    if (!rst && (m_ovr || s_ovr != 0 || s_ferr != 0)) begin
      err($sformatf("co loi bat thuong m_ovr=%b s_ovr=%b ferr=%b", m_ovr, s_ovr, s_ferr));
      m_clr = 1; s_clr = 4'hF;
    end else begin m_clr = 0; s_clr = '0; end
  endtask

  function automatic bit quiet();
    return !m_busy && s_busy == 0 && (&dut.ss_n) && q_msel.size() == 0 && burst_left == 0 &&
           q_srx[0].size() == 0 && q_srx[1].size() == 0 && q_srx[2].size() == 0 && q_srx[3].size() == 0;
  endfunction

  task automatic drain(input string who);
    int t = 0;
    while (!quiet() && t < 400000) begin cycle(); t++; end
    if (t >= 400000) err({who, ": TIMEOUT (treo hoac mat word)"});
    repeat (20) cycle();
  endtask

  task automatic new_cfg();
    cpol = $urandom_range(0, 1); cpha = $urandom_range(0, 1); lsb = $urandom_range(0, 1);
    case ($urandom_range(0, 3))
      0: nbits = 6'd15;
      1: nbits = 6'd63;
      default: nbits = $urandom_range(15, 40);
    endcase
    for (int i = 0; i < 4; i++) begin s_def[i] = {$urandom, $urandom}; s_def[i][15:0] = 16'hFFF0 + i; end
    repeat (10) cycle();
  endtask

  // gui them word cho toi khi slave TX FIFO duoc lay het (khong duoc mat word nao)
  task automatic flush_slaves();
    for (int s = 0; s < 4; s++) begin
      int guard = 0;
      while (q_stx[s].size() > 0 && guard < 12) begin
        burst_sel = s; burst_left = 1; burst_gap = 0;
        drain("flush");
        guard++;
      end
      if (q_stx[s].size() > 0) err($sformatf("slave %0d: %0d word nap vao TX FIFO khong bao gio duoc gui", s, q_stx[s].size()));
      q_stx[s].delete();
    end
  endtask

  task automatic random_reset();
    int d;
    gen_m = 1; gen_s = 1;
    d = $urandom_range(20, 4000);
    repeat (d) cycle();
    d = $urandom_range(0, 7); #(d);  // reset khong dong bo voi clk
    rst = 1; gen_m = 0; gen_s = 0; burst_left = 0; burst_gap = 0;
    m_wr = 0; s_wr = 0; m_rd = 0; s_rd = 0;
    #1;
    if (dut.ss_n !== 4'hF || dut.sclk !== 1'b0) err("trong reset: ss_n/sclk khong ve mac dinh");
    repeat ($urandom_range(1, 4)) @(posedge clk);
    d = $urandom_range(1, 4); #(d); rst = 0;
    q_msel.delete(); e_idx = 0;
    for (int i = 0; i < 4; i++) begin q_srx[i].delete(); q_stx[i].delete(); end
    if (m_busy || !m_empty || s_empty !== 4'hF || m_ovr || s_ovr != 0 || s_und != 0 || s_ferr != 0)
      err("sau reset: trang thai khong sach");
    st_rst++;
    // chay lai NGAY (khong cho)
    burst_sel = $urandom_range(0, 3); burst_left = $urandom_range(1, 4);
    drain("sau reset");
  endtask

  initial begin
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    if (!$value$plusargs("eps=%d", eps)) eps = 40;
    void'($urandom(seed));
    repeat (5) cycle(); rst = 0; repeat (5) cycle();

    for (int e = 0; e < eps; e++) begin
      drain("truoc episode");
      new_cfg();
      gen_m = 1; gen_s = 1; churn = 1;
      repeat (30000) cycle();
      gen_m = 0; gen_s = 0;
      drain("cuoi episode");
      flush_slaves();
    end
    // reset ngau nhien
    for (int r = 0; r < 4 * eps; r++) begin
      if (r % 4 == 0) begin drain("truoc reset"); new_cfg(); end
      random_reset();
    end

    $display("word=%0d (data=%0d default=%0d) FIFO can giua burst=%0d, nap slave khi busy=%0d, doi cfg khi busy=%0d, reset=%0d",
             st_words, st_data, st_def, st_dry, st_mid_wr, st_cfg, st_rst);
    $display("=== %s: tb_stress seed %0d (%0d loi) ===", errors ? "FAIL" : "PASS", seed, errors);
    tb_done = 1;
    if (STANDALONE) $finish;
  end
endmodule
