`timescale 1ns/1ps
//  tb_master_latch : spi_master_top noi vong miso = mosi; doi TOAN BO cau hinh
//  ngay giua word -> word dang gui phai theo ban chot (RX == TX theo nbits cu)
module tb_master_latch #(parameter bit STANDALONE = 1);   // tb_all dat = 0
  bit tb_done = 0;   // tb_all doc co nay
  logic clk = 0, rst = 1;
  always #5 clk = ~clk;
  logic cpol = 0, cpha = 0, lsb = 0, wr = 0, rd = 0;
  logic [5:0]  nbits = 7;
  logic [15:0] dvsr = 5, su = 1, ho = 1, tu = 1;
  logic [63:0] wd = '0;
  wire [63:0] q;
  wire full, empty, busy, ovr, sclk, mosi;
  wire [3:0] ss_n;
  spi_master_top dut (.i_clk(clk), .i_rst(rst), .i_cpol(cpol), .i_cpha(cpha), .i_lsb_first(lsb), .i_nbits(nbits),
    .i_dvsr(dvsr), .i_ss_setup(su), .i_ss_hold(ho), .i_ss_turn(tu), .i_wr(wr), .i_wr_data(wd), .i_wr_sel(2'd0),
    .i_wr_cont(1'b0), .o_tx_full(full), .i_rd(rd), .o_rd_data(q), .o_rx_empty(empty), .o_busy(busy),
    .o_overrun(ovr), .i_clr_flags(1'b0), .i_miso(mosi), .o_sclk(sclk), .o_mosi(mosi), .o_ss_n(ss_n));
  int errors = 0, seed, edges, n, t, t_ss, t_end, per_bad, t_last, k;
  logic sd;
  task automatic rand_cfg();
    cpol = $urandom_range(0, 1); cpha = $urandom_range(0, 1); lsb = $urandom_range(0, 1);
    nbits = $urandom_range(0, 63); dvsr = $urandom_range(2, 12);
    su = $urandom_range(0, 9); ho = $urandom_range(0, 9); tu = $urandom_range(0, 9);
  endtask
  initial begin
    if (!$value$plusargs("seed=%d", seed)) seed = 1;
    void'($urandom(seed));
    repeat (4) @(posedge clk); #1 rst = 0;
    for (int i = 0; i < 3000; i++) begin
      logic [63:0] d, exp;
      int c_n, c_half;
      rand_cfg();
      repeat (3) @(posedge clk); #1;
      d = {$urandom, $urandom};
      c_n = nbits + 1; c_half = dvsr + 1;
      exp = (c_n == 64) ? d : (d & ((64'd1 << c_n) - 1));
      wd = d; wr = 1; @(posedge clk); #1; wr = 0;
      while (&ss_n) begin @(posedge clk); #1; end     // da chot cau hinh
      sd = sclk; edges = 0; t = 0; t_last = 0;
      while (busy && t < 5000) begin
        @(posedge clk); #1; t++;
        if (sclk !== sd && !(&ss_n)) begin
          if (edges > 0 && (t - t_last) != c_half) errors++;
          edges++; t_last = t;
        end
        sd = sclk;
        if ($urandom_range(0, 3) == 0 && !(&ss_n)) rand_cfg();   // pha cau hinh giua word
      end
      if (t >= 5000) begin errors++; rst = 1; @(posedge clk); #1 rst = 0; end
      else begin
        if (edges != 2 * c_n) errors++;
        if (empty || q !== exp) begin errors++; if (errors < 10) $display("word %0d: got %h exp %h", i, q, exp); end
        rd = 1; @(posedge clk); #1; rd = 0;
      end
    end
    // ---- gia tri timing lon (16 bit): kiem tra do rong bo dem va bo so sanh ----
    begin
      logic [15:0] vals [6] = '{16'h00FF, 16'h0100, 16'h5555, 16'hAAAA, 16'h8000, 16'hFFFF};
      for (int i = 0; i < 6; i++) begin
        int t_low, exp_low;
        cpol = i[0]; cpha = 0; lsb = 0; nbits = 0;   // 1 bit
        dvsr = vals[i]; su = vals[(i+1)%6]; ho = vals[(i+2)%6]; tu = vals[(i+3)%6];
        repeat (3) @(posedge clk); #1;
        wd = 64'h1; wr = 1; @(posedge clk); #1; wr = 0;
        while (&ss_n) begin @(posedge clk); #1; end
        t_low = 0;
        while (!(&ss_n)) begin @(posedge clk); #1; t_low++; end
        exp_low = (su + 1) + 2 * (dvsr + 1) + (ho + 1);
        if (t_low != exp_low) begin errors++; $display("timing lon %h: ss_n thap %0d, ky vong %0d", vals[i], t_low, exp_low); end
        t_low = 0;
        while (busy) begin @(posedge clk); #1; t_low++; end
        if (t_low != tu + 1) begin errors++; $display("turn lon: %0d, ky vong %0d", t_low, tu + 1); end
        if (empty || q !== 64'h1) errors++;
        rd = 1; @(posedge clk); #1; rd = 0;
      end
    end
    $display("=== %s: tb_master_latch seed %0d (%0d loi) ===", errors ? "FAIL" : "PASS", seed, errors);
    tb_done = 1;
    if (STANDALONE) $finish;
  end
endmodule
