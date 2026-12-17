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
// Arquivo: tb/tb_alu_control.v
//=============================================================================

// Verifica a traducao de (alu_op, funct) para o codigo de 4 bits da ULA e que os
// PARAMETROS de funct realmente mandam: uma segunda instancia (dut_p) com
// TODOS os funct trocados tem que reconhecer cada codigo novo como a operacao
// certa e deixar de reconhecer os antigos (saida indefinida).
`timescale 1ns/1ps

module tb_alu_control;

    reg  [1:0] alu_op;
    reg  [5:0] funct;
    wire [3:0] alu_ctrl;

    integer erros = 0;
    integer testes = 0;

    alu_control dut (
        .alu_op(alu_op),
        .funct(funct),
        .alu_ctrl(alu_ctrl)
    );

    // Instancia parametrizada: os 6 funct DIFERENTES do padrao
    wire [3:0] alu_ctrl_p;
    alu_control #(
        .FUNCT_ADD(6'b110000), .FUNCT_SUB(6'b110001), .FUNCT_AND(6'b110010),
        .FUNCT_OR(6'b110011), .FUNCT_SLT(6'b110100), .FUNCT_SLL(6'b111111)
    ) dut_p (
        .alu_op(alu_op),
        .funct(funct),
        .alu_ctrl(alu_ctrl_p)
    );

    task check_p;
        input [1:0] op;
        input [5:0] fn;
        input [3:0] esperado;
        input [8*48-1:0] nome;
        begin
            alu_op = op; funct = fn;
            #1;
            testes = testes + 1;
            if (alu_ctrl_p !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: alu_ctrl=%b (esperado=%b)", nome, alu_ctrl_p, esperado);
            end else begin
                $display("OK     [%0s]: alu_ctrl=%b", nome, alu_ctrl_p);
            end
        end
    endtask

    task check;
        input [1:0] op;
        input [5:0] fn;
        input [3:0] esperado;
        input [8*10-1:0] nome;
        begin
            alu_op = op; funct = fn;
            #1;
            testes = testes + 1;
            if (alu_ctrl !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: alu_ctrl=%b (esperado=%b)", nome, alu_ctrl, esperado);
            end else begin
                $display("OK     [%0s]: alu_ctrl=%b", nome, alu_ctrl);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_alu_control.vcd");
        $dumpvars(0, tb_alu_control);

        $display("=== Testbench ALU Control ===");

        check(2'b00, 6'bxxxxxx, 4'b0010, "lw/sw/addi->ADD");
        check(2'b01, 6'bxxxxxx, 4'b0110, "beq/bne->SUB");
        check(2'b10, 6'b100000, 4'b0010, "R:add");
        check(2'b10, 6'b100010, 4'b0110, "R:sub");
        check(2'b10, 6'b100100, 4'b0000, "R:and");
        check(2'b10, 6'b100101, 4'b0001, "R:or");
        check(2'b10, 6'b101010, 4'b0111, "R:slt");
        check(2'b10, 6'b000000, 4'b0100, "R:sll");

        // ---- Parametros de funct (dut_p: add=30 sub=31 and=32 or=33 slt=34 sll=3F)
        check_p(2'b10, 6'b110000, 4'b0010, "param: novo funct do add e' add");
        check_p(2'b10, 6'b110001, 4'b0110, "param: novo funct do sub e' sub");
        check_p(2'b10, 6'b110010, 4'b0000, "param: novo funct do and e' and");
        check_p(2'b10, 6'b110011, 4'b0001, "param: novo funct do or e' or");
        check_p(2'b10, 6'b110100, 4'b0111, "param: novo funct do slt e' slt");
        check_p(2'b10, 6'b111111, 4'b0100, "param: novo funct do sll e' sll");
        // funct ANTIGOS (padrao MIPS) nao podem mais ser reconhecidos
        check_p(2'b10, 6'b100000, 4'bxxxx, "param: funct antigo do add nao vale");
        check_p(2'b10, 6'b100010, 4'bxxxx, "param: funct antigo do sub nao vale");
        check_p(2'b10, 6'b100100, 4'bxxxx, "param: funct antigo do and nao vale");
        check_p(2'b10, 6'b100101, 4'bxxxx, "param: funct antigo do or nao vale");
        check_p(2'b10, 6'b101010, 4'bxxxx, "param: funct antigo do slt nao vale");
        check_p(2'b10, 6'b000000, 4'bxxxx, "param: funct antigo do sll nao vale");
        // alu_op 00/01 nao olham o funct: continuam ADD / SUB
        check_p(2'b00, 6'bxxxxxx, 4'b0010, "param: alu_op=00 continua ADD");
        check_p(2'b01, 6'bxxxxxx, 4'b0110, "param: alu_op=01 continua SUB");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
