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
// Arquivo: tb/tb_instruction_memory.v
//=============================================================================

// Carrega um arquivo .bin com valores conhecidos e verifica se cada
// endereco de palavra retorna o valor correto.
`timescale 1ns/1ps

module tb_instruction_memory;

    parameter WIDTH      = 32;
    parameter ADDR_WIDTH = 32;
    parameter MEM_WORDS  = 256;

    reg  [ADDR_WIDTH-1:0] address;
    wire [WIDTH-1:0]      instruction;

    integer erros = 0;
    integer testes = 0;

    instruction_memory #(
        .WIDTH(WIDTH), .ADDR_WIDTH(ADDR_WIDTH), .MEM_WORDS(MEM_WORDS),
        .INIT_FILE("tb/mem_test.bin")
    ) dut (
        .address(address),
        .instruction(instruction)
    );

    task check;
        input [ADDR_WIDTH-1:0] addr;
        input [WIDTH-1:0]      esperado;
        begin
            address = addr;
            #1;
            testes = testes + 1;
            if (instruction !== esperado) begin
                erros = erros + 1;
                $display("FALHOU: endereco=%0d instruction=%h (esperado=%h)", addr, instruction, esperado);
            end else begin
                $display("OK: endereco=%0d instruction=%h", addr, instruction);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_instruction_memory.vcd");
        $dumpvars(0, tb_instruction_memory);

        $display("=== Testbench Memoria de Instrucoes ===");

        // Enderecos em bytes: palavra 0 -> 0, palavra 1 -> 4, palavra 2 -> 8, ...
        check(0,  32'h00000000);
        check(4,  32'h11111111);
        check(8,  32'h22222222);
        check(12, 32'h33333333);
        check(16, 32'hdeadbeef);

        // Os 2 bits baixos do endereco sao ignorados (instrucao alinhada em 4 bytes)
        check(6,  32'h11111111);

        // Alem do fim do arquivo a memoria vale 0 (NOP), nunca X
        check(100, 32'h00000000);

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
