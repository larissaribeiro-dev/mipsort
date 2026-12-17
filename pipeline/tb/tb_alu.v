// =============================================================================
// MIPSort - Processador MIPS (disciplina de Arquitetura de Sistemas Digitais e
// Laboratorio) - UFAM - Depto. de Engenharia da Computacao
//
// Autores:
//   Larissa Rafaela Ribeiro de Souza
//   Samy Mallmann
//   Paulo Filho
// Assistencia de desenvolvimento, revisao e correcoes: Claude (Anthropic)
//
// Arquivo: tb/tb_alu.v
// =============================================================================

// Testa a ULA para cada operacao suportada, incluindo casos de borda
// (numeros negativos, resultado zero, flag zero e deslocamentos).
`timescale 1ns/1ps

module tb_alu;

    parameter WIDTH = 32;

    reg  [WIDTH-1:0] a, b;
    reg  [3:0]       alu_ctrl;
    wire [WIDTH-1:0] result;
    wire             zero;

    integer erros = 0;
    integer testes = 0;

    alu #(.WIDTH(WIDTH)) dut (
        .a(a),
        .b(b),
        .alu_ctrl(alu_ctrl),
        .result(result),
        .zero(zero)
    );

    task check;
        input [WIDTH-1:0] esperado;
        input esperadob_zero;
        input [8*20-1:0]  nome;
        begin
            testes = testes + 1;
            #1;
            if (result !== esperado || zero !== esperadob_zero) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: a=%0d b=%0d ctrl=%b -> result=%0d (esp=%0d) zero=%b (esp=%b)",
                         nome, $signed(a), $signed(b), alu_ctrl, $signed(result), $signed(esperado), zero, esperadob_zero);
            end else begin
                $display("OK     [%0s]: a=%0d b=%0d ctrl=%b -> result=%0d, zero=%b",
                         nome, $signed(a), $signed(b), alu_ctrl, $signed(result), zero);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_alu.vcd");
        $dumpvars(0, tb_alu);

        $display("=== Testbench ULA ===");

        // AND
        a = 32'hFF00FF00; b = 32'h0FF00FF0; alu_ctrl = 4'b0000;
        check(32'h0F000F00, 1'b0, "AND");

        // OR
        a = 32'hFF00FF00; b = 32'h0FF00FF0; alu_ctrl = 4'b0001;
        check(32'hFFF0FFF0, 1'b0, "OR");

        // ADD simples
        a = 32'd10; b = 32'd15; alu_ctrl = 4'b0010;
        check(32'd25, 1'b0, "ADD simples");

        // ADD com resultado zero
        a = -32'd5; b = 32'd5; alu_ctrl = 4'b0010;
        check(32'd0, 1'b1, "ADD -> zero");

        // SUB simples
        a = 32'd20; b = 32'd8; alu_ctrl = 4'b0110;
        check(32'd12, 1'b0, "SUB simples");

        // SUB com resultado negativo
        a = 32'd5; b = 32'd10; alu_ctrl = 4'b0110;
        check(-32'd5, 1'b0, "SUB negativo");

        // SUB igual -> zero flag ativada (essencial para BEQ/BNE)
        a = 32'd7; b = 32'd7; alu_ctrl = 4'b0110;
        check(32'd0, 1'b1, "SUB igual (branch)");

        // SLT verdadeiro (a < b)
        a = -32'd3; b = 32'd4; alu_ctrl = 4'b0111;
        check(32'd1, 1'b0, "SLT verdadeiro");

        // SLT falso (a >= b)
        a = 32'd9; b = 32'd2; alu_ctrl = 4'b0111;
        check(32'd0, 1'b1, "SLT falso");

        // NOR
        a = 32'h0000FFFF; b = 32'hFFFF0000; alu_ctrl = 4'b1100;
        check(32'h00000000, 1'b1, "NOR");

        // SLL (usado para indexar vetores: indice * 4)
        a = 32'd1; b = 32'd2; alu_ctrl = 4'b0100;
        check(32'd4, 1'b0, "SLL (1 << 2)");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule