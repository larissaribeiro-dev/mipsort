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
// Arquivo: tb/tb_branch_jump_pipeline.v
//=============================================================================

// Teste direcionado de desvios (beq / bne / j) no pipeline. Regra deste teste:
// toda instrucao que DEVE SER PULADA escreve num registrador (ou palavra de
// memoria) EXCLUSIVO, conferido como 0 no final. Assim um desvio que nao
// pula, ou um flush que falha, e' detectado (se a instrucao pulada escrevesse
// o mesmo registrador da seguinte, o valor final mascararia o erro).
//
// Cobre: beq/bne tomado e nao tomado, laco para tras (offset negativo),
// jump, branch dependente da instrucao imediatamente anterior (stall),
// branch dependente de lw (load-use no branch), desvio "na sombra" de outro
// desvio tomado, e store executado na trajetoria errada (deve ser descartado).
`timescale 1ns/1ps

module tb_branch_jump_pipeline;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer k;

    mips_pipeline_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(64), .DATA_MEM_WORDS(64),
        .INSTR_INIT_FILE(""), .DATA_INIT_FILE("")
    ) dut (
        .clk(clk), .reset(reset),
        .debug_addr({WIDTH{1'b0}}), .debug_data()
    );

    always #5 clk = ~clk;

    // Numeros dos registradores usados
    localparam [4:0] ZERO = 0, AT = 1, V0 = 2, V1 = 3, A0 = 4, A1 = 5, A2 = 6, A3 = 7,
                     T0 = 8, T1 = 9, T2 = 10, T3 = 11, T4 = 12, T5 = 13, T6 = 14, T7 = 15,
                     S0 = 16, S1 = 17, S2 = 18, S3 = 19, S4 = 20, S5 = 21, S6 = 22, S7 = 23,
                     T8 = 24, T9 = 25, K0 = 26, K1 = 27, GP = 28, SP = 29, FP = 30, RA = 31;
    localparam [5:0] OPC_ADDI = 6'h08, OPC_LW = 6'h23, OPC_SW = 6'h2B,
                     OPC_BEQ = 6'h04, OPC_BNE = 6'h05, OPC_J = 6'h02;
    localparam [5:0] F_ADD = 6'h20, F_SLL = 6'h00;

    // Montagem de instrucoes
    function [31:0] r_type;
        input [4:0] rs, rt, rd, shamt;
        input [5:0] funct;
        begin r_type = {6'b0, rs, rt, rd, shamt, funct}; end
    endfunction
    function [31:0] i_type;
        input [5:0]  op;
        input [4:0]  rs, rt;
        input [15:0] imm;
        begin i_type = {op, rs, rt, imm}; end
    endfunction
    function [31:0] j_type;
        input [5:0]  op;
        input [25:0] addr;
        begin j_type = {op, addr}; end
    endfunction

    // Coloca a proxima instrucao na memoria de instrucoes (indice n = palavra)
    integer n;
    task emit;
        input [31:0] instr;
        begin
            dut.IMEM.mem[n] = instr;
            n = n + 1;
        end
    endtask

    task check_reg;
        input [4:0]       reg_num;
        input [WIDTH-1:0] esperado;
        input [8*44-1:0]  nome;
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

    task check_mem;
        input integer     indice;
        input [WIDTH-1:0] esperado;
        input [8*44-1:0]  nome;
        begin
            testes = testes + 1;
            if (dut.DMEM.mem[indice] !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: mem[%0d] = %0d (esperado=%0d)", nome, indice, dut.DMEM.mem[indice], esperado);
            end else begin
                $display("OK     [%0s]: mem[%0d] = %0d", nome, indice, dut.DMEM.mem[indice]);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32 (ver comentario em tb_mips_pipeline_top.v).
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_branch_jump_pipeline.vcd");
            $dumpvars(0, tb_branch_jump_pipeline);
        end

        // Espera o zerar inicial da memoria de instrucoes (feito em t=0)
        // antes de escrever o programa nela.
        #1;
        for (k = 0; k < 64; k = k + 1)
            dut.IMEM.mem[k] = 32'd0;
        n = 0;

        emit(i_type(OPC_ADDI, ZERO, T0, 16'd5));            //  0: t0 = 5
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd5));            //  1: t1 = 5
        emit(i_type(OPC_ADDI, ZERO, T2, 16'd7));            //  2: t2 = 7
        emit(i_type(OPC_BEQ,  T0, T1, 16'd1));              //  3: beq t0,t1,+1  (tomado; t1 escrito ha 2 instr.)
        emit(i_type(OPC_ADDI, ZERO, S0, 16'd1));            //  4: s0 = 1        (PULADA)
        emit(i_type(OPC_BEQ,  T0, T2, 16'd1));              //  5: beq t0,t2,+1  (NAO tomado)
        emit(i_type(OPC_ADDI, ZERO, S1, 16'd2));            //  6: s1 = 2        (executa)
        emit(i_type(OPC_BNE,  T0, T2, 16'd1));              //  7: bne t0,t2,+1  (tomado)
        emit(i_type(OPC_ADDI, ZERO, S2, 16'd3));            //  8: s2 = 3        (PULADA)
        emit(i_type(OPC_BNE,  T0, T1, 16'd1));              //  9: bne t0,t1,+1  (NAO tomado)
        emit(i_type(OPC_ADDI, ZERO, S3, 16'd4));            // 10: s3 = 4        (executa)
        emit(i_type(OPC_ADDI, ZERO, T3, 16'd3));            // 11: t3 = 3
        emit(i_type(OPC_ADDI, T3, T3, 16'hFFFF));           // 12: t3 -= 1       (alvo do laco)
        emit(i_type(OPC_ADDI, S4, S4, 16'd1));              // 13: s4 += 1
        emit(i_type(OPC_BNE,  T3, ZERO, 16'hFFFD));         // 14: bne t3,$0,-3  (laco para tras, 3 voltas)
        emit(j_type(OPC_J, 26'd17));                        // 15: j 17
        emit(i_type(OPC_ADDI, ZERO, S5, 16'd9));            // 16: s5 = 9        (PULADA)
        emit(i_type(OPC_ADDI, ZERO, S6, 16'd6));            // 17: s6 = 6        (alvo do j)
        emit(i_type(OPC_ADDI, ZERO, T4, 16'd7));            // 18: t4 = 7
        emit(i_type(OPC_BEQ,  T4, T2, 16'd1));              // 19: beq t4,t2,+1  (tomado; t4 acabou de ser escrito)
        emit(i_type(OPC_ADDI, ZERO, S7, 16'd8));            // 20: s7 = 8        (PULADA)
        emit(i_type(OPC_SW,   ZERO, T2, 16'd0));            // 21: sw t2,0($0)   (mem[0] = 7)
        emit(i_type(OPC_LW,   ZERO, T5, 16'd0));            // 22: lw t5,0($0)
        emit(i_type(OPC_BNE,  T5, T2, 16'd1));              // 23: bne t5,t2,+1  (branch logo apos lw; NAO tomado)
        emit(i_type(OPC_ADDI, ZERO, T8, 16'd11));           // 24: t8 = 11       (executa)
        emit(i_type(OPC_BEQ,  T5, T2, 16'd1));              // 25: beq t5,t2,+1  (tomado)
        emit(i_type(OPC_ADDI, ZERO, T9, 16'd12));           // 26: t9 = 12       (PULADA)
        emit(i_type(OPC_BEQ,  T0, T1, 16'd2));              // 27: beq t0,t1,+2  (tomado, pula 28 e 29)
        emit(i_type(OPC_BEQ,  T0, T0, 16'd5));              // 28: beq t0,t0,+5  (trajetoria errada: NAO pode desviar)
        emit(i_type(OPC_ADDI, ZERO, K0, 16'd13));           // 29: k0 = 13       (PULADA)
        emit(i_type(OPC_ADDI, ZERO, K1, 16'd14));           // 30: k1 = 14       (alvo; executa)
        emit(j_type(OPC_J, 26'd35));                        // 31: j 35
        emit(i_type(OPC_SW,   ZERO, T2, 16'd40));           // 32: sw t2,40($0)  (trajetoria errada: mem[10] deve ficar 0)
        emit(i_type(OPC_ADDI, ZERO, GP, 16'd15));           // 33: gp = 15       (PULADA)
        emit(i_type(OPC_ADDI, ZERO, SP, 16'd16));           // 34: sp = 16       (PULADA)
        emit(i_type(OPC_ADDI, ZERO, FP, 16'd17));           // 35: fp = 17       (alvo do j; executa)
        emit(i_type(OPC_BEQ,  T0, T1, 16'd1));              // 36: beq t0,t1,+1  (tomado)
        emit(i_type(OPC_SW,   ZERO, T2, 16'd44));           // 37: sw t2,44($0)  (PULADA: mem[11] deve ficar 0)
        emit(i_type(OPC_ADDI, ZERO, RA, 16'd18));           // 38: ra = 18       (executa)
        emit(j_type(OPC_J, 26'd39));                        // 39: j 39          (fim: laco infinito)

        $display("=== Teste direcionado de desvios (beq / bne / j) - Pipeline ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        // ~60 instrucoes dinamicas + stalls/flushes; 250 ciclos e' folga de sobra
        repeat (250) @(posedge clk);
        #1;

        check_reg(S0, 0,  "beq tomado pula (s0 deve ser 0)");
        check_reg(S1, 2,  "beq nao tomado segue (s1=2)");
        check_reg(S2, 0,  "bne tomado pula (s2 deve ser 0)");
        check_reg(S3, 4,  "bne nao tomado segue (s3=4)");
        check_reg(T3, 0,  "laco com bne para tras: t3=0");
        check_reg(S4, 3,  "laco com bne para tras: 3 voltas");
        check_reg(S5, 0,  "j pula (s5 deve ser 0)");
        check_reg(S6, 6,  "alvo do j executa (s6=6)");
        check_reg(S7, 0,  "beq dependente de addi anterior pula");
        check_reg(T8, 11, "bne logo apos lw, nao tomado (t8=11)");
        check_reg(T9, 0,  "beq apos lw, tomado pula (t9=0)");
        check_reg(K0, 0,  "instr. apos desvio tomado nao executa");
        check_reg(K1, 14, "desvio na sombra nao desvia (k1=14)");
        check_reg(GP, 0,  "j pula gp (deve ser 0)");
        check_reg(SP, 0,  "j pula sp (deve ser 0)");
        check_reg(FP, 17, "alvo do segundo j executa (fp=17)");
        check_reg(RA, 18, "ultimo alvo executa (ra=18)");
        check_mem(0,  7,  "sw antes do lw gravou 7");
        check_mem(10, 0,  "sw na trajetoria errada (apos j) descartado");
        check_mem(11, 0,  "sw pulado por branch nao grava");

        testes = testes + 1;
        if (dut.pc !== 156 && dut.pc !== 160) begin
            erros = erros + 1;
            $display("FALHOU [PC final]: %0d (esperado=156 ou 160, laco 'j 39')", dut.pc);
        end else begin
            $display("OK     [PC final]: %0d (preso no laco 'j 39')", dut.pc);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
