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
// Arquivo: tb/tb_branch_ex_pipeline.v
//=============================================================================

// Teste da decisao de desvio no EX (versao "pipeline rapida"). Com o branch
// decidido no EX, um desvio tomado tem DUAS instrucoes no caminho errado (uma
// em IF/ID e outra em ID/EX), e as duas tem que ser descartadas. Tambem
// confere que o branch usa o forwarding (EX/MEM e MEM/WB) em vez de stall,
// que um branch tomado no EX ganha de um j que esteja no ID ao mesmo tempo,
// e que um j parado por load-use nao se descarta sozinho.
// Mesma regra do tb_branch_jump_pipeline: toda instrucao pulada escreve num
// registrador/palavra exclusivo, conferido como 0 no final.
`timescale 1ns/1ps

module tb_branch_ex_pipeline;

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
        #1;
        for (k = 0; k < 64; k = k + 1)
            dut.IMEM.mem[k] = 32'd0;
        n = 0;

        emit(i_type(OPC_ADDI, ZERO, T0, 16'd5));            //  0: t0 = 5
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd5));            //  1: t1 = 5
        // 2 instrucoes no caminho errado: uma escreve registrador, outra memoria
        emit(i_type(OPC_BEQ,  T0, T1, 16'd2));              //  2: beq t0,t1,+2 (tomado)
        emit(i_type(OPC_ADDI, ZERO, S0, 16'd1));            //  3: s0 = 1   (PULADA - estava em ID quando o beq decidiu)
        emit(i_type(OPC_SW,   ZERO, T0, 16'd4));            //  4: sw ->mem[1] (PULADA - estava em IF)
        emit(i_type(OPC_ADDI, ZERO, S1, 16'd2));            //  5: s1 = 2   (alvo)
        // branch usando resultado da instrucao IMEDIATAMENTE anterior (forward EX/MEM)
        emit(i_type(OPC_ADDI, ZERO, T2, 16'd9));            //  6: t2 = 9
        emit(i_type(OPC_BNE,  T2, T0, 16'd2));              //  7: bne t2,t0,+2 (tomado: 9 != 5)
        emit(i_type(OPC_ADDI, ZERO, S2, 16'd3));            //  8: s2 = 3   (PULADA)
        emit(i_type(OPC_ADDI, ZERO, S3, 16'd4));            //  9: s3 = 4   (PULADA)
        // branch usando resultado de 2 instrucoes antes (forward MEM/WB), nao tomado
        emit(i_type(OPC_ADDI, ZERO, T3, 16'd5));            // 10: t3 = 5
        emit(i_type(OPC_ADDI, ZERO, T4, 16'd1));            // 11: t4 = 1
        emit(i_type(OPC_BNE,  T3, T0, 16'd1));              // 12: bne t3,t0,+1 (NAO tomado: 5 == 5)
        emit(i_type(OPC_ADDI, ZERO, S4, 16'd5));            // 13: s4 = 5   (executa)
        // branch tomado no EX com um j no ID ao mesmo tempo: o branch ganha
        emit(i_type(OPC_BEQ,  T3, T0, 16'd3));              // 14: beq t3,t0,+3 -> 18 (tomado)
        emit(j_type(OPC_J, 26'd30));                        // 15: j 30     (caminho errado: NAO pode pular)
        emit(i_type(OPC_ADDI, ZERO, S5, 16'd6));            // 16: s5 = 6   (PULADA)
        emit(i_type(OPC_ADDI, ZERO, S6, 16'd7));            // 17: s6 = 7   (PULADA)
        emit(i_type(OPC_ADDI, ZERO, S7, 16'd8));            // 18: s7 = 8   (alvo do beq)
        // branch logo depois de lw (load-use continua com 1 stall), tomado
        emit(i_type(OPC_SW,   ZERO, T2, 16'd8));            // 19: mem[2] = 9
        emit(i_type(OPC_LW,   ZERO, T5, 16'd8));            // 20: t5 = 9
        emit(i_type(OPC_BEQ,  T5, T2, 16'd2));              // 21: beq t5,t2,+2 (tomado)
        emit(i_type(OPC_ADDI, ZERO, T8, 16'd11));           // 22: t8 = 11  (PULADA)
        emit(i_type(OPC_ADDI, ZERO, T9, 16'd12));           // 23: t9 = 12  (PULADA)
        emit(i_type(OPC_ADDI, ZERO, K0, 16'd13));           // 24: k0 = 13  (alvo)
        // j parado por load-use: o campo rt do j (bits 20:16) coincide com o
        // destino do lw, entao a hazard unit segura o j 1 ciclo. O flush do
        // jump so' pode sair depois do stall, senao o proprio j e' descartado.
        // (13<<16 cai fora da memoria de 64 palavras; o indice volta pra 28)
        emit(i_type(OPC_LW,   ZERO, T5, 16'd8));            // 25: t5 = 9 (destino = $13)
        emit(j_type(OPC_J, (26'd13 << 16) | 26'd28));       // 26: j 28 (rt = $13 -> stall)
        emit(i_type(OPC_ADDI, ZERO, GP, 16'd1));            // 27: gp = 1   (PULADA)
        emit(i_type(OPC_ADDI, ZERO, SP, 16'd7));            // 28: sp = 7   (alvo do j)
        emit(j_type(OPC_J, 26'd29));                        // 29: j 29     (fim)
        for (k = 30; k < 38; k = k + 1) begin                // 30..37: nao podem executar
            n = k; emit(i_type(OPC_ADDI, ZERO, K1, 16'd99));
        end

        $display("=== Teste do desvio decidido no EX - Pipeline ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;
        repeat (150) @(posedge clk);
        #1;

        check_reg(S0, 0,  "1a instr. apos beq tomado descartada");
        check_mem(1,  0,  "2a instr. (sw) apos beq tomado descartada");
        check_reg(S1, 2,  "alvo do beq executa (s1=2)");
        check_reg(S2, 0,  "bne c/ forward EX/MEM: 1a pulada");
        check_reg(S3, 0,  "bne c/ forward EX/MEM: 2a pulada");
        check_reg(S4, 5,  "bne c/ forward MEM/WB nao tomado");
        check_reg(S5, 0,  "beq no EX ganha do j no ID (s5=0)");
        check_reg(S6, 0,  "beq no EX ganha do j no ID (s6=0)");
        check_reg(S7, 8,  "alvo do beq executa (s7=8)");
        check_reg(K1, 0,  "j no caminho errado nao pulou");
        check_reg(T8, 0,  "beq apos lw: 1a pulada");
        check_reg(T9, 0,  "beq apos lw: 2a pulada");
        check_reg(K0, 13, "alvo do beq apos lw executa");
        check_mem(2,  9,  "sw antes do lw gravou 9");
        check_reg(GP, 0,  "j parado por load-use ainda pula (gp=0)");
        check_reg(SP, 7,  "alvo do j parado executa (sp=7)");

        testes = testes + 1;
        if (dut.pc !== 116 && dut.pc !== 120) begin
            erros = erros + 1;
            $display("FALHOU [PC final]: %0d (esperado=116 ou 120, laco 'j 29')", dut.pc);
        end else begin
            $display("OK     [PC final]: %0d (preso no laco 'j 29')", dut.pc);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);
        $finish;
    end

endmodule
