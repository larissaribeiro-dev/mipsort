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
// Arquivo: tb/tb_pipeline_hazards.v
//=============================================================================

// Teste direcionado de hazards de dados no pipeline (forwarding e stall de
// load-use), com o processador completo. Cada trecho do programa mira um
// caminho especifico: forwarding EX/MEM e MEM/WB em rs e em rt, escrita em $0
// (nunca pode ser encaminhada), instrucao sw cujo rt coincide com o operando
// da seguinte (sw NAO escreve registrador, entao nao pode gerar forwarding),
// sll com operando encaminhado, load-use em rs, em rt, no dado de um sw e em
// sll, dado de sw encaminhado, e leitura de memoria nunca escrita (deve dar 0,
// nao X).
`timescale 1ns/1ps

module tb_pipeline_hazards;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer k;

    mips_pipeline_top #(
        .WIDTH(WIDTH), .REG_ADDR_WIDTH(5),
        .INSTR_MEM_WORDS(128), .DATA_MEM_WORDS(64),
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
            $dumpfile("sim/tb_pipeline_hazards.vcd");
            $dumpvars(0, tb_pipeline_hazards);
        end

        // Espera o zerar inicial da memoria de instrucoes (feito em t=0)
        // antes de escrever o programa nela.
        #1;
        for (k = 0; k < 128; k = k + 1)
            dut.IMEM.mem[k] = 32'd0;
        n = 0;

        emit(i_type(OPC_ADDI, ZERO, T0, 16'd3));            // t0 = 3
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd4));            // t1 = 4
        // (1) forwarding MEM/WB no rt (t1 escrito 2 instrucoes antes)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd99));           // (enchimento)
        emit(r_type(T0, T1, S0, 5'd0, F_ADD));              // s0 = t0 + t1 = 7
        // (2) forwarding MEM/WB no rs
        emit(i_type(OPC_ADDI, ZERO, T2, 16'd5));            // t2 = 5
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd98));           // (enchimento)
        emit(r_type(T2, T0, S1, 5'd0, F_ADD));              // s1 = t2 + t0 = 8
        // (3) forwarding EX/MEM nos dois operandos
        emit(r_type(S1, S1, S2, 5'd0, F_ADD));              // s2 = s1 + s1 = 16
        // (4) escritas em $0 nunca podem ser encaminhadas, em nenhuma distancia
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd5));          // $0 <- 5 (ignorado)
        emit(r_type(T0, ZERO, S3, 5'd0, F_ADD));            // s3 = t0 + $0 = 3      (rt, dist. 1)
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd6));          // $0 <- 6 (ignorado)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd97));           // (enchimento)
        emit(r_type(T0, ZERO, S4, 5'd0, F_ADD));            // s4 = t0 + $0 = 3      (rt, dist. 2)
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd7));          // $0 <- 7 (ignorado)
        emit(r_type(ZERO, T0, S5, 5'd0, F_ADD));            // s5 = $0 + t0 = 3      (rs, dist. 1)
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd8));          // $0 <- 8 (ignorado)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd96));           // (enchimento)
        emit(r_type(ZERO, T0, S6, 5'd0, F_ADD));            // s6 = $0 + t0 = 3      (rs, dist. 2)
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd9));          // $0 <- 9 (ignorado)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd95));           // (enchimento)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd94));           // (enchimento)
        emit(r_type(T0, ZERO, S7, 5'd0, F_ADD));            // s7 = t0 + $0 = 3      (rt, escrita e leitura no mesmo ciclo)
        emit(i_type(OPC_ADDI, ZERO, ZERO, 16'd10));         // $0 <- 10 (ignorado)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd93));           // (enchimento)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd92));           // (enchimento)
        emit(r_type(ZERO, T0, K0, 5'd0, F_ADD));            // k0 = $0 + t0 = 3      (rs, escrita e leitura no mesmo ciclo)
        // (5) sw NAO escreve registrador: o rt do sw nao pode ser encaminhado
        emit(i_type(OPC_ADDI, ZERO, T8, 16'd21));           // t8 = 21
        emit(i_type(OPC_SW,   ZERO, T8, 16'd4));            // sw t8,4($0)   (mem[1] = 21; resultado da ULA = 4)
        emit(r_type(T0, T8, K1, 5'd0, F_ADD));              // k1 = t0 + t8 = 24     (rt igual ao rt do sw, dist. 1)
        emit(i_type(OPC_SW,   ZERO, T8, 16'd8));            // sw t8,8($0)   (mem[2] = 21; resultado da ULA = 8)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd89));           // (enchimento)
        emit(r_type(T8, T0, GP, 5'd0, F_ADD));              // gp = t8 + t0 = 24     (rs igual ao rt do sw, dist. 2)
        // (6) sll com operando (rt) encaminhado
        emit(i_type(OPC_ADDI, ZERO, T3, 16'd3));            // t3 = 3
        emit(r_type(ZERO, T3, SP, 5'd2, F_SLL));            // sp = t3 << 2 = 12     (EX/MEM)
        emit(i_type(OPC_ADDI, ZERO, T4, 16'd5));            // t4 = 5
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd88));           // (enchimento)
        emit(r_type(ZERO, T4, FP, 5'd2, F_SLL));            // fp = t4 << 2 = 20     (MEM/WB)
        // (7) load-use
        emit(i_type(OPC_ADDI, ZERO, T5, 16'd7));            // t5 = 7
        emit(i_type(OPC_SW,   ZERO, T5, 16'd0));            // mem[0] = 7 (dado encaminhado do EX/MEM)
        emit(i_type(OPC_LW,   ZERO, T6, 16'd0));            // t6 = mem[0] = 7
        emit(r_type(T0, T6, RA, 5'd0, F_ADD));              // ra = t0 + t6 = 10     (load-use so' no rt)
        emit(i_type(OPC_LW,   ZERO, T7, 16'd0));            // t7 = 7
        emit(i_type(OPC_SW,   ZERO, T7, 16'd12));           // mem[3] = t7 = 7       (load-use no dado do sw; mem[0] nao pode ser tocada)
        emit(i_type(OPC_LW,   ZERO, T9, 16'd0));            // t9 = 7
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd87));           // (enchimento)
        emit(r_type(T9, T9, V0, 5'd0, F_ADD));              // v0 = t9 + t9 = 14     (sem stall; MEM/WB)
        emit(i_type(OPC_LW,   ZERO, V1, 16'd0));            // v1 = 7
        emit(r_type(V1, V1, A0, 5'd0, F_ADD));              // a0 = v1 + v1 = 14     (load-use nos dois operandos)
        emit(i_type(OPC_LW,   ZERO, A2, 16'd0));            // a2 = 7
        emit(r_type(ZERO, A2, A3, 5'd1, F_SLL));            // a3 = a2 << 1 = 14     (load-use no sll)
        // (8) dado do sw encaminhado (EX/MEM e MEM/WB)
        emit(i_type(OPC_ADDI, ZERO, T4, 16'd42));           // t4 = 42
        emit(i_type(OPC_SW,   ZERO, T4, 16'd16));           // mem[4] = 42           (EX/MEM)
        emit(i_type(OPC_ADDI, ZERO, T3, 16'd77));           // t3 = 77
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd86));           // (enchimento)
        emit(i_type(OPC_SW,   ZERO, T3, 16'd20));           // mem[5] = 77           (MEM/WB)
        // (9) memoria nunca escrita vale 0 (nao X)
        emit(i_type(OPC_LW,   ZERO, T5, 16'd200));          // t5 = mem[50] = 0
        // (10) prioridade EX/MEM sobre MEM/WB (mesmo registrador em duas etapas)
        emit(i_type(OPC_ADDI, ZERO, T7, 16'd1));            // t7 = 1
        emit(i_type(OPC_ADDI, T7, T7, 16'd1));              // t7 = 2
        emit(i_type(OPC_ADDI, T7, T7, 16'd1));              // t7 = 3
        emit(r_type(T7, T7, T8, 5'd0, F_ADD));              // t8 = 6
        // (11) lw com destino $0 seguido de leitura de $0
        emit(i_type(OPC_LW,   ZERO, ZERO, 16'd0));          // $0 <- mem[0] (ignorado)
        emit(r_type(ZERO, T0, T6, 5'd0, F_ADD));            // t6 = $0 + t0 = 3
        emit(j_type(OPC_J, n[25:0]));                      // fim: j para si mesmo (laco infinito)

        $display("=== Teste direcionado de hazards (forwarding / load-use) - Pipeline ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        repeat (200) @(posedge clk);
        #1;

        check_reg(S0, 7,  "forward MEM/WB no rt");
        check_reg(S1, 8,  "forward MEM/WB no rs");
        check_reg(S2, 16, "forward EX/MEM nos 2 operandos");
        check_reg(S3, 3,  "$0 no rt, dist. 1: nao encaminha");
        check_reg(S4, 3,  "$0 no rt, dist. 2: nao encaminha");
        check_reg(S5, 3,  "$0 no rs, dist. 1: nao encaminha");
        check_reg(S6, 3,  "$0 no rs, dist. 2: nao encaminha");
        check_reg(S7, 3,  "$0 no rt, escrita no mesmo ciclo");
        check_reg(K0, 3,  "$0 no rs, escrita no mesmo ciclo");
        check_reg(K1, 24, "sw nao gera forward no rt (dist. 1)");
        check_reg(GP, 24, "sw nao gera forward no rs (dist. 2)");
        check_reg(SP, 12, "sll com forward EX/MEM");
        check_reg(FP, 20, "sll com forward MEM/WB");
        check_reg(RA, 10, "load-use so' no rt");
        check_reg(V0, 14, "lw a distancia 2 (forward MEM/WB)");
        check_reg(A0, 14, "load-use nos dois operandos");
        check_reg(A3, 14, "load-use no sll");
        check_reg(T5, 0,  "lw de memoria nunca escrita = 0");
        check_reg(T8, 6,  "prioridade EX/MEM sobre MEM/WB");
        check_reg(T6, 3,  "lw para $0 seguido de leitura de $0");
        check_mem(0, 7,   "mem[0] intacta (bolha nao escreve)");
        check_mem(1, 21,  "sw dado com forward (mem[1])");
        check_mem(2, 21,  "sw dado com forward (mem[2])");
        check_mem(3, 7,   "sw com load-use no dado");
        check_mem(4, 42,  "sw com forward EX/MEM");
        check_mem(5, 77,  "sw com forward MEM/WB");

        // $0 do banco de registradores nunca pode ser escrito
        testes = testes + 1;
        if (dut.RF.regs[0] !== 0) begin
            erros = erros + 1;
            $display("FALHOU [regs[0]]: %0d (esperado=0)", dut.RF.regs[0]);
        end else begin
            $display("OK     [regs[0]]: $0 do banco continua 0");
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
