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
// Arquivo: tb/tb_adder.v
//=============================================================================

// Testa o somador: soma simples, PC+4, offset de branch negativo, zero e
// estouro (aritmetica modular).
`timescale 1ns/1ps

module tb_adder;

    parameter WIDTH = 32;

    reg  [WIDTH-1:0] a, b;
    wire [WIDTH-1:0] result;

    integer erros = 0;
    integer testes = 0;

    adder #(.WIDTH(WIDTH)) dut (.a(a), .b(b), .result(result));

    task check;
        input [WIDTH-1:0] va;
        input [WIDTH-1:0] vb;
        input [WIDTH-1:0] esperado;
        input [8*30-1:0]  nome;
        begin
            a = va; b = vb;
            #1;
            testes = testes + 1;
            if (result !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: %0d + %0d = %0d (esperado=%0d)", nome, $signed(va), $signed(vb), $signed(result), $signed(esperado));
            end else begin
                $display("OK     [%0s]: %0d + %0d = %0d", nome, $signed(va), $signed(vb), $signed(result));
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_adder.vcd");
        $dumpvars(0, tb_adder);

        $display("=== Testbench Somador ===");

        check(0, 0, 0, "zero + zero");
        check(10, 20, 30, "soma simples");
        check(32'h00000040, 4, 32'h00000044, "PC + 4");
        check(32'h00000020, -12, 32'h00000014, "PC+4 + offset negativo");
        check({WIDTH{1'b1}}, 1, 0, "estouro (max + 1 = 0)");
        check({1'b0, {(WIDTH-1){1'b1}}}, 1, {1'b1, {(WIDTH-1){1'b0}}}, "maior positivo + 1");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
