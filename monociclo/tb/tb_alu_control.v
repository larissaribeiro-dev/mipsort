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

// Verifica a traducao de (alu_op, funct) para o codigo de 4 bits da ULA.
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

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
