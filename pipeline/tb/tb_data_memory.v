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
// Arquivo: tb/tb_data_memory.v
//=============================================================================

// Testa leitura de valores pre-carregados, escrita sincrona e que a
// escrita so' ocorre quando mem_write=1.
`timescale 1ns/1ps

module tb_data_memory;

    parameter WIDTH      = 32;
    parameter ADDR_WIDTH = 32;
    parameter MEM_WORDS  = 256;

    reg                    clk = 0;
    reg                    mem_write;
    reg  [ADDR_WIDTH-1:0]  address;
    reg  [WIDTH-1:0]       write_data;
    wire [WIDTH-1:0]       read_data;
    reg  [ADDR_WIDTH-1:0]  debug_addr;
    wire [WIDTH-1:0]       debug_data;

    integer erros = 0;
    integer testes = 0;

    data_memory #(
        .WIDTH(WIDTH), .ADDR_WIDTH(ADDR_WIDTH), .MEM_WORDS(MEM_WORDS),
        .INIT_FILE("tb/mem_test.bin")
    ) dut (
        .clk(clk), .mem_write(mem_write),
        .address(address), .write_data(write_data), .read_data(read_data),
        .debug_addr(debug_addr), .debug_data(debug_data)
    );

    always #5 clk = ~clk;

    task check_read;
        input [ADDR_WIDTH-1:0] addr;
        input [WIDTH-1:0]      esperado;
        input [8*30-1:0]       nome;
        begin
            address = addr;
            #1;
            testes = testes + 1;
            if (read_data !== esperado) begin
                erros = erros + 1;
                $display("FALHOU [%0s]: endereco=%0d read_data=%h (esperado=%h)", nome, addr, read_data, esperado);
            end else begin
                $display("OK     [%0s]: endereco=%0d read_data=%h", nome, addr, read_data);
            end
        end
    endtask

    initial begin
        // Gera o arquivo de onda (.vcd) em sim/ para abrir no GTKWave
        $dumpfile("sim/tb_data_memory.vcd");
        $dumpvars(0, tb_data_memory);

        $display("=== Testbench Memoria de Dados ===");
        mem_write = 0; address = 0; write_data = 0; debug_addr = 0;

        // Leitura de valor pre-carregado
        check_read(8, 32'h22222222, "leitura pre-carregada");

        // Escrita sincrona
        mem_write = 1; address = 20; write_data = 32'hCAFECAFE;
        @(posedge clk); #1;
        mem_write = 0;
        check_read(20, 32'hCAFECAFE, "leitura apos escrita");

        // Garante estado conhecido no endereco antes do proximo teste
        mem_write = 1; address = 24; write_data = 32'h00000000;
        @(posedge clk); #1;
        mem_write = 0;

        // Escrita nao deve ocorrer quando mem_write=0
        address = 24; write_data = 32'hFFFFFFFF;
        @(posedge clk); #1; // mem_write continua 0, nada deve ser escrito
        check_read(24, 32'h00000000, "sem escrita quando mem_write=0");

        // Posicao nunca escrita nem carregada comeca zerada (nao X)
        check_read(100, 32'h00000000, "memoria inicia zerada");

        // Porta de debug: leitura independente da porta principal
        // (principal em 20 = CAFECAFE, debug em 8 = 22222222)
        address = 20; debug_addr = 8;
        #1;
        testes = testes + 1;
        if (debug_data !== 32'h22222222 || read_data !== 32'hCAFECAFE) begin
            erros = erros + 1;
            $display("FALHOU [porta de debug]: debug_data=%h (esp=22222222) read_data=%h (esp=cafecafe)", debug_data, read_data);
        end else begin
            $display("OK     [porta de debug independente]: debug_data=%h read_data=%h", debug_data, read_data);
        end

        // Debug enxerga a escrita feita pela porta principal
        mem_write = 1; address = 8; write_data = 32'h12345678;
        @(posedge clk); #1;
        mem_write = 0;
        testes = testes + 1;
        if (debug_data !== 32'h12345678) begin
            erros = erros + 1;
            $display("FALHOU [debug ve escrita]: debug_data=%h (esp=12345678)", debug_data);
        end else begin
            $display("OK     [debug ve escrita]: debug_data=%h", debug_data);
        end

        $display("=== Resultado: %0d/%0d testes passaram ===", testes - erros, testes);
        if (erros == 0)
            $display("TODOS OS TESTES PASSARAM");
        else
            $display("%0d TESTE(S) FALHARAM", erros);

        $finish;
    end

endmodule
