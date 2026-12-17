//=============================================================================
// MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
// Laboratorio) - UFAM - Depto. de Engenharia da Computacao
//
// Autores:
//   Larissa Rafaela Ribeiro de Souza
//   Samy Mallmann
//   Paulo Filho
// Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
//
// Arquivo: tb/tb_mips_monociclo_top.v
//=============================================================================

// "Smoke test" do processador monociclo completo: roda um programa curto e
// sintetico (tb/smoke_test.bin, gerado por tb/assemble_smoke_test.py) que
// exercita addi, add, sub, sw, lw, beq (tomado e nao tomado), sll e j, e
// verifica o estado final do banco de registradores e da memoria de dados.
// O monociclo executa 1 instrucao por ciclo, sem stalls.
// =============================================================================
`timescale 1ns/1ps

module tb_mips_monociclo_top;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;

    mips_monociclo_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64), .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE("tb/smoke_test.bin"), .DATA_INIT_FILE("")
    ) dut (
        .clk(clk), .reset(reset),
        .debug_addr({WIDTH{1'b0}}), .debug_data()
    );

    always #5 clk = ~clk;

    task check_reg;
        input [4:0] reg_num;
        input [31:0] esperado;
        input [8*40-1:0] nome;
        begin
            testes = testes + 1;
            if (dut.RF.regs[reg_num] !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: $%0d = %0d (esperado=%0d)", nome, reg_num, $signed(dut.RF.regs[reg_num]), $signed(esperado));
            end else begin
                $display("OK     [%0s]: $%0d = %0d", nome, reg_num, $signed(dut.RF.regs[reg_num]));
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32: as execucoes com WIDTH = 16/64 (teste de
        // parametrizacao) gravariam no MESMO arquivo e o sobrescreveriam com
        // sinais de outra largura (pc[63:0] etc.), e os .gtkw pedem [31:0].
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_mips_monociclo_top.vcd");
            $dumpvars(0, tb_mips_monociclo_top);
        end

        $display("=== Smoke Test: Processador MIPS Monociclo Completo ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        // Monociclo: 1 instrucao por ciclo, sem stalls. 40 ciclos e' folga
        // de sobra para as ~21 instrucoes dinamicas do smoke test.
        repeat (40) @(posedge clk);
        #1;

        check_reg(8,  32'd5,   "t0");
        check_reg(9,  32'd10,  "t1");
        check_reg(10, 32'd15,  "t2");
        check_reg(11, 32'd10,  "t3");
        check_reg(12, 32'd10,  "t4");
        check_reg(13, 32'd20,  "t5");
        check_reg(14, 32'd222, "t6 (branch tomado deve pular o 111)");
        check_reg(15, 32'd20,  "t7 (sll)");
        check_reg(16, 32'd777, "s0 (jump deve pular o 999)");

        testes = testes + 1;
        if (dut.DMEM.mem[0] !== 32'd10) begin
            erros = erros + 1;
            $display("FALHOU [mem[0]]: %0d (esperado=10)", dut.DMEM.mem[0]);
        end else begin
            $display("OK     [mem[0]]: %0d", dut.DMEM.mem[0]);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
