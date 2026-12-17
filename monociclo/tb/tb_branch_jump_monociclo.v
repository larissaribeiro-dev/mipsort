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
// Arquivo: tb/tb_branch_jump_monociclo.v
//=============================================================================

// Teste DIRECIONADO de desvios (beq, bne, j) no processador monociclo.
//
// Por que existe: no smoke test, a instrucao que deve ser pulada escreve no
// MESMO registrador da instrucao seguinte, entao nao da' para saber se ela foi
// mesmo pulada; e no programa de ordenacao o bne tomado tem um caminho
// alternativo que da' o mesmo resultado. Aqui, cada instrucao "que deve ser
// pulada" escreve num registrador EXCLUSIVO, que precisa continuar em 0, e
// cada instrucao "que deve executar" escreve outro registrador exclusivo.
// Assim, qualquer desvio que falhe (ou que dispare sem dever) muda um
// registrador que e' conferido.
//
// O programa e' montado dentro do proprio testbench (nao depende de .bin).
//
//  idx  instrucao                 efeito esperado
//   0   addi $t0, $0, 5
//   1   addi $t1, $0, 5
//   2   addi $t2, $0, 7
//   3   beq  $t0, $t1, +1         tomado (5==5)      -> pula a instr. 4
//   4   addi $s0, $0, 1           PULADA             -> $s0 continua 0
//   5   beq  $t0, $t2, +1         NAO tomado (5!=7)  -> executa a instr. 6
//   6   addi $s1, $0, 2           executa            -> $s1 = 2
//   7   bne  $t0, $t2, +1         tomado (5!=7)      -> pula a instr. 8
//   8   addi $s2, $0, 3           PULADA             -> $s2 continua 0
//   9   bne  $t0, $t1, +1         NAO tomado (5==5)  -> executa a instr. 10
//  10   addi $s3, $0, 4           executa            -> $s3 = 4
//  11   addi $t3, $0, 3           contador do laco
//  12   addi $t3, $t3, -1         <- inicio do laco
//  13   addi $s4, $s4, 1          conta as voltas
//  14   bne  $t3, $0, -3          desvio para TRAS (offset negativo), 2 vezes
//  15   j    17                   tomado             -> pula a instr. 16
//  16   addi $s5, $0, 9           PULADA             -> $s5 continua 0
//  17   addi $s6, $0, 6           executa (alvo do j) -> $s6 = 6
//  18   j    18                   laco final (halt)  -> PC fica em 72
// =============================================================================
`timescale 1ns/1ps

module tb_branch_jump_monociclo;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer k;

    mips_monociclo_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64), .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE(""), .DATA_INIT_FILE("")
    ) dut (
        .clk(clk), .reset(reset),
        .debug_addr({WIDTH{1'b0}}), .debug_data()
    );

    always #5 clk = ~clk;

    // Numeros dos registradores usados
    localparam [4:0] ZERO = 0, T0 = 8, T1 = 9, T2 = 10, T3 = 11,
                     S0 = 16, S1 = 17, S2 = 18, S3 = 19, S4 = 20, S5 = 21, S6 = 22;
    localparam [5:0] OPC_ADDI = 6'h08, OPC_BEQ = 6'h04, OPC_BNE = 6'h05, OPC_J = 6'h02;

    // Montagem de instrucoes (I-type e J-type)
    function [31:0] i_type;
        input [5:0]  op;
        input [4:0]  rs, rt;
        input [15:0] imm;
        begin
            i_type = {op, rs, rt, imm};
        end
    endfunction

    function [31:0] j_type;
        input [5:0]  op;
        input [25:0] addr;
        begin
            j_type = {op, addr};
        end
    endfunction

    task check_reg;
        input [4:0]       reg_num;
        input [WIDTH-1:0] esperado;
        input [8*40-1:0]  nome;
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
        // So' para WIDTH = 32 (ver comentario em tb_mips_monociclo_top.v).
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_branch_jump_monociclo.vcd");
            $dumpvars(0, tb_branch_jump_monociclo);
        end

        // Carrega o programa direto na memoria de instrucoes (tudo o mais = NOP)
        for (k = 0; k < 64; k = k + 1)
            dut.IMEM.mem[k] = 32'd0;

        dut.IMEM.mem[0]  = i_type(OPC_ADDI, ZERO, T0, 16'd5);
        dut.IMEM.mem[1]  = i_type(OPC_ADDI, ZERO, T1, 16'd5);
        dut.IMEM.mem[2]  = i_type(OPC_ADDI, ZERO, T2, 16'd7);
        dut.IMEM.mem[3]  = i_type(OPC_BEQ,  T0, T1, 16'd1);
        dut.IMEM.mem[4]  = i_type(OPC_ADDI, ZERO, S0, 16'd1);
        dut.IMEM.mem[5]  = i_type(OPC_BEQ,  T0, T2, 16'd1);
        dut.IMEM.mem[6]  = i_type(OPC_ADDI, ZERO, S1, 16'd2);
        dut.IMEM.mem[7]  = i_type(OPC_BNE,  T0, T2, 16'd1);
        dut.IMEM.mem[8]  = i_type(OPC_ADDI, ZERO, S2, 16'd3);
        dut.IMEM.mem[9]  = i_type(OPC_BNE,  T0, T1, 16'd1);
        dut.IMEM.mem[10] = i_type(OPC_ADDI, ZERO, S3, 16'd4);
        dut.IMEM.mem[11] = i_type(OPC_ADDI, ZERO, T3, 16'd3);
        dut.IMEM.mem[12] = i_type(OPC_ADDI, T3, T3, 16'hFFFF);      // -1
        dut.IMEM.mem[13] = i_type(OPC_ADDI, S4, S4, 16'd1);
        dut.IMEM.mem[14] = i_type(OPC_BNE,  T3, ZERO, 16'hFFFD);    // -3
        dut.IMEM.mem[15] = j_type(OPC_J, 26'd17);
        dut.IMEM.mem[16] = i_type(OPC_ADDI, ZERO, S5, 16'd9);
        dut.IMEM.mem[17] = i_type(OPC_ADDI, ZERO, S6, 16'd6);
        dut.IMEM.mem[18] = j_type(OPC_J, 26'd18);

        $display("=== Teste direcionado de desvios (beq / bne / j) - Monociclo ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        // ~30 instrucoes dinamicas; 80 ciclos e' folga de sobra
        repeat (80) @(posedge clk);
        #1;

        check_reg(S0, 0, "beq tomado pula (s0 deve ser 0)");
        check_reg(S1, 2, "beq nao tomado segue (s1=2)");
        check_reg(S2, 0, "bne tomado pula (s2 deve ser 0)");
        check_reg(S3, 4, "bne nao tomado segue (s3=4)");
        check_reg(T3, 0, "laco com bne para tras: t3=0");
        check_reg(S4, 3, "laco com bne para tras: 3 voltas");
        check_reg(S5, 0, "j pula (s5 deve ser 0)");
        check_reg(S6, 6, "alvo do j executa (s6=6)");

        testes = testes + 1;
        if (dut.pc !== 72) begin
            erros = erros + 1;
            $display("FALHOU [PC final]: %0d (esperado=72, laco 'j 18')", dut.pc);
        end else begin
            $display("OK     [PC final]: %0d (preso no laco 'j 18')", dut.pc);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
