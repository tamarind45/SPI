`timescale 1ns/1ps
//============================================================================//
// tb_all : chay ca 5 testbench trong 1 lan mo phong
//   Khong can define hay -top: tb_all la noi duy nhat goi cac tb khac
//   Plusargs dung chung: +seed=N +rounds=M (tb_spi) +eps=K (tb_stress)
//============================================================================//
module tb_all;
  tb_fifo #(.STANDALONE(0)) u_fifo ();
  tb_master_latch #(.STANDALONE(0)) u_master_latch ();
  tb_spi #(.STANDALONE(0)) u_spi ();
  tb_slave_async #(.STANDALONE(0)) u_slave_async ();
  tb_stress #(.STANDALONE(0)) u_stress ();

  initial begin
    int total;
    wait (u_fifo.tb_done && u_master_latch.tb_done && u_spi.tb_done &&
          u_slave_async.tb_done && u_stress.tb_done);
    total = u_fifo.errors + u_master_latch.errors + u_spi.errors +
            u_slave_async.errors + u_stress.errors;
    $display("---------------- TONG KET ----------------");
    $display("  tb_fifo         : %0d loi", u_fifo.errors);
    $display("  tb_master_latch : %0d loi", u_master_latch.errors);
    $display("  tb_spi          : %0d loi", u_spi.errors);
    $display("  tb_slave_async  : %0d loi", u_slave_async.errors);
    $display("  tb_stress       : %0d loi", u_stress.errors);
    if (total == 0) $display("##### TAT CA PASS #####");
    else            $display("##### CO TEST FAIL (%0d loi) #####", total);
    $finish;
  end
endmodule
