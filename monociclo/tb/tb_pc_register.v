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
// Arquivo: tb/tb_pc_register.v
//=============================================================================

// Testa o registrador do PC: reset sincrono (so' age na borda do clock),
// carga do proximo PC a cada borda e prioridade do reset sobre next_pc.
`timescale 1ns/1ps

module tb_pc_register;

    parameter WIDTH = 32;

    reg              clk = 0;
    reg              reset;
    reg  [WIDTH-1:0] next_pc;
    wire [WIDTH-1:0] pc;

    integer erros = 0;
    integer testes = 0;

    pc_register #(.WIDTH(WIDTH)) dut (
        .clk(clk), .reset(reset), .next_pc(next_pc), .pc(pc)
    );

    always #5 clk = ~clk;

    task check;
        input [WIDTH-1:0] esperado;
        input [8*40-1:0]  nome;
        begin
            testes = testes + 1;
            if (pc !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: pc=%0d (esperado=%0d)", nome, pc, esperado);
            end else begin
                $display("OK     [%0s]: pc=%0d", nome, pc);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_pc_register.vcd");
        $dumpvars(0, tb_pc_register);

        $display("=== Testbench Registrador do PC ===");

        // Reset inicial
        reset = 1; next_pc = 32'd100;
        @(posedge clk); #1;
        check(0, "reset zera o PC");

        // Reset ainda ativo: next_pc deve ser ignorado
        next_pc = 32'd200;
        @(posedge clk); #1;
        check(0, "reset tem prioridade sobre next_pc");

        // Libera o reset: a proxima borda carrega next_pc
        reset = 0; next_pc = 32'd4;
        @(posedge clk); #1;
        check(4, "carrega next_pc (4)");

        next_pc = 32'd8;
        @(posedge clk); #1;
        check(8, "carrega next_pc (8)");

        // Muda next_pc SEM borda de clock: pc nao pode mudar
        next_pc = 32'd999;
        #2;
        check(8, "sem borda de clock, pc nao muda");

        // Reset e' sincrono: subir reset nao zera antes da borda
        reset = 1;
        #2;
        check(8, "reset e' sincrono (espera a borda)");
        @(posedge clk); #1;
        check(0, "reset zera na borda");

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
