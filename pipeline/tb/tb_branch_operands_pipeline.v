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
// Arquivo: tb/tb_branch_operands_pipeline.v
//=============================================================================

// Teste direcionado dos OPERANDOS do beq/bne (escrito para a versao com
// decisao no ID; continua valido e passando com a decisao no EX):
//  - o rt produzido pela instrucao imediatamente anterior (stall do branch) e
//    o produzido 2 instrucoes antes tambem tem que ser considerado;
//  - o comparador tem que olhar TODOS os bits: valores que diferem so' no bit
//    mais significativo, ou so' num bit acima do 15, nao podem ser "iguais".
// Toda instrucao que DEVE SER PULADA escreve num registrador exclusivo,
// conferido como 0 no final.
`timescale 1ns/1ps

module tb_branch_operands_pipeline;

    // Largura do datapath (o script de testes tambem roda com 16 e 64)
    parameter WIDTH = 32;

    reg clk = 0;
    reg reset;

    integer erros = 0;
    integer testes = 0;
    integer k;
    integer resto;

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

    // Emite "sll rd,rd,total" em passos de ate' 31 (shamt tem 5 bits)
    task emit_shl;
        input [4:0]   rd;
        input integer total;
        begin
            resto = total;
            while (resto > 0) begin
                if (resto > 31) begin
                    emit(r_type(ZERO, rd, rd, 5'd31, F_SLL));
                    resto = resto - 31;
                end else begin
                    emit(r_type(ZERO, rd, rd, resto[4:0], F_SLL));
                    resto = 0;
                end
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave.
        // So' para WIDTH = 32 (ver comentario em tb_mips_pipeline_top.v).
        if (WIDTH == 32) begin
            $dumpfile("sim/tb_branch_operands_pipeline.vcd");
            $dumpvars(0, tb_branch_operands_pipeline);
        end

        // Espera o zerar inicial da memoria de instrucoes (feito em t=0)
        #1;
        for (k = 0; k < 128; k = k + 1)
            dut.IMEM.mem[k] = 32'd0;
        n = 0;

        emit(i_type(OPC_ADDI, ZERO, T0, 16'd5));            // t0 = 5
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd9));            // t1 = 9 (valor ANTIGO)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd1));            // (enchimento)
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd2));            // (enchimento)
        // (1) rt produzido pela instrucao imediatamente anterior
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd5));            // t1 = 5
        emit(i_type(OPC_BEQ,  T0, T1, 16'd1));              // beq t0,t1,+1  (TOMADO: t1 novo = 5)
        emit(i_type(OPC_ADDI, ZERO, S0, 16'd1));            // s0 = 1        (PULADA)
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd7));            // t1 = 7
        emit(i_type(OPC_BNE,  T0, T1, 16'd1));              // bne t0,t1,+1  (TOMADO: 5 != 7)
        emit(i_type(OPC_ADDI, ZERO, S1, 16'd2));            // s1 = 2        (PULADA)
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd5));            // t1 = 5
        emit(i_type(OPC_BNE,  T0, T1, 16'd1));              // bne t0,t1,+1  (NAO tomado: 5 == 5)
        emit(i_type(OPC_ADDI, ZERO, S2, 16'd3));            // s2 = 3        (executa)
        // (2) rt produzido 2 instrucoes antes
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd9));            // t1 = 9
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd3));            // (enchimento)
        emit(i_type(OPC_BEQ,  T0, T1, 16'd1));              // beq t0,t1,+1  (NAO tomado: 5 != 9)
        emit(i_type(OPC_ADDI, ZERO, S3, 16'd4));            // s3 = 4        (executa)
        emit(i_type(OPC_ADDI, ZERO, T1, 16'd5));            // t1 = 5
        emit(i_type(OPC_ADDI, ZERO, AT, 16'd4));            // (enchimento)
        emit(i_type(OPC_BEQ,  T0, T1, 16'd1));              // beq t0,t1,+1  (TOMADO)
        emit(i_type(OPC_ADDI, ZERO, S4, 16'd5));            // s4 = 5        (PULADA)
        // (3) valores que diferem so' no bit mais significativo
        emit(i_type(OPC_ADDI, ZERO, T2, 16'd1));            // t2 = 1
        emit_shl(T2, WIDTH - 1);                            // t2 = 1 << (WIDTH-1)
        emit(i_type(OPC_BEQ,  T2, ZERO, 16'd1));            // beq t2,$0,+1  (NAO tomado: difere no MSB)
        emit(i_type(OPC_ADDI, ZERO, S5, 16'd6));            // s5 = 6        (executa)
        emit(i_type(OPC_BNE,  T2, ZERO, 16'd1));            // bne t2,$0,+1  (TOMADO)
        emit(i_type(OPC_ADDI, ZERO, S6, 16'd7));            // s6 = 7        (PULADA)
        emit(r_type(T2, ZERO, T3, 5'd0, F_ADD));            // t3 = t2 (copia)
        emit(i_type(OPC_BEQ,  T2, T3, 16'd1));              // beq t2,t3,+1  (TOMADO: iguais, MSB ligado)
        emit(i_type(OPC_ADDI, ZERO, S7, 16'd8));            // s7 = 8        (PULADA)
        // (4) valores que diferem so' num bit acima do 15 (so' existe se WIDTH > 16)
        if (WIDTH > 16) begin
            emit(i_type(OPC_ADDI, ZERO, T4, 16'd1));        // t4 = 1
            emit_shl(T4, 16);                               // t4 = 1 << 16
            emit(i_type(OPC_BEQ,  T4, ZERO, 16'd1));        // beq t4,$0,+1  (NAO tomado: difere no bit 16)
            emit(i_type(OPC_ADDI, ZERO, T8, 16'd9));        // t8 = 9        (executa)
            emit(i_type(OPC_BNE,  T4, ZERO, 16'd1));        // bne t4,$0,+1  (TOMADO)
            emit(i_type(OPC_ADDI, ZERO, T9, 16'd10));       // t9 = 10       (PULADA)
        end
        emit(j_type(OPC_J, n[25:0]));                       // fim: j para si mesmo

        $display("=== Teste direcionado dos operandos de beq/bne - Pipeline ===");
        reset = 1;
        repeat (2) @(posedge clk);
        reset = 0;

        repeat (300) @(posedge clk);
        #1;

        check_reg(S0, 0, "beq c/ rt de ID/EX, tomado (s0=0)");
        check_reg(S1, 0, "bne c/ rt de ID/EX, tomado (s1=0)");
        check_reg(S2, 3, "bne c/ rt de ID/EX, nao tomado (s2=3)");
        check_reg(S3, 4, "beq c/ rt 2 instr. antes, nao tomado");
        check_reg(S4, 0, "beq c/ rt 2 instr. antes, tomado");
        check_reg(S5, 6, "beq: so' o MSB difere, nao toma");
        check_reg(S6, 0, "bne: so' o MSB difere, toma");
        check_reg(S7, 0, "beq: iguais com MSB ligado, toma");
        if (WIDTH > 16) begin
            check_reg(T8, 9, "beq: so' o bit 16 difere, nao toma");
            check_reg(T9, 0, "bne: so' o bit 16 difere, toma");
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
