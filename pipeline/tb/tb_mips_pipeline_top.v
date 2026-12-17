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
// Arquivo: tb/tb_mips_pipeline_top.v
//=============================================================================

// "Smoke test" do processador completo: roda o programa em
// tb/smoke_test.bin (gerado por tb/assemble_smoke_test.py) e verifica o
// estado final do banco de registradores e da memoria de dados.
//
// Este teste NAO e' o programa de ordenacao do trabalho - serve so' para
// validar que o pipeline inteiro (com forwarding, stalls e branches)
// funciona corretamente antes de rodar o programa real.
`timescale 1ns/1ps

module tb_mips_pipeline_top;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;

    mips_pipeline_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64), .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE("tb/smoke_test.bin"), .DATA_INIT_FILE("")
    ) dut (
        .clk(clk), .reset(reset),
        .debug_addr({WIDTH{1'b0}}), .debug_data()
    );

    always #5 clk = ~clk;

    // O Icarus nao grava arrays no .vcd: fios espelho dos registradores
    // usados pelo smoke test, so' para observa-los no GTKWave.
    wire [WIDTH-1:0] reg_t0 = dut.RF.regs[8];
    wire [WIDTH-1:0] reg_t1 = dut.RF.regs[9];
    wire [WIDTH-1:0] reg_t2 = dut.RF.regs[10];
    wire [WIDTH-1:0] reg_t3 = dut.RF.regs[11];
    wire [WIDTH-1:0] reg_t4 = dut.RF.regs[12];
    wire [WIDTH-1:0] reg_t5 = dut.RF.regs[13];
    wire [WIDTH-1:0] reg_t6 = dut.RF.regs[14];
    wire [WIDTH-1:0] reg_t7 = dut.RF.regs[15];
    wire [WIDTH-1:0] reg_s0 = dut.RF.regs[16];
    wire [WIDTH-1:0] dmem0  = dut.DMEM.mem[0];

    task check_reg;
        input [4:0] reg_num;
        input [WIDTH-1:0] esperado;
        input [8*10-1:0] nome;
        begin
            testes = testes + 1;
            if (dut.RF.regs[reg_num] !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: $%0d = %0d (esperado=%0d)", nome, reg_num, dut.RF.regs[reg_num], esperado);
            end else begin
                $display("OK     [%0s]: $%0d = %0d", nome, reg_num, dut.RF.regs[reg_num]);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32: as execucoes com WIDTH=16/64 sobrescreveriam o
        // mesmo arquivo e os sinais de 32 bits sumiriam do GTKWave.
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_mips_pipeline_top.vcd");
            $dumpvars(0, tb_mips_pipeline_top);
        end

        $display("=== Smoke Test: Processador MIPS Pipeline Completo ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        // Ciclos suficientes para as 21 instrucoes + stalls + esvaziar o pipeline
        repeat (100) @(posedge clk);
        #1;

        check_reg(8,  32'd5,   "t0");
        check_reg(9,  32'd10,  "t1");
        check_reg(10, 32'd15,  "t2");
        check_reg(11, 32'd10,  "t3");
        check_reg(12, 32'd10,  "t4");
        check_reg(13, 32'd20,  "t5");
        check_reg(14, 32'd222, "t6 (alvo do branch tomado)");
        check_reg(24, 32'd0,   "t8 (branch tomado pulou o 111)");
        check_reg(15, 32'd20,  "t7 (sll)");
        check_reg(16, 32'd777, "s0 (alvo do jump)");
        check_reg(25, 32'd0,   "t9 (jump pulou o 999)");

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
