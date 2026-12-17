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
// Arquivo: rtl/sign_extend.v
//=============================================================================

// Extensor de sinal generico (IN_WIDTH -> OUT_WIDTH). Usado no imediato de
// 16 bits das instrucoes tipo I. Se OUT_WIDTH <= IN_WIDTH a saida e'
// simplesmente truncada (nao ha extensao a fazer).

module sign_extend #(
    parameter IN_WIDTH  = 16,
    parameter OUT_WIDTH = 32
) (
    input  wire [IN_WIDTH-1:0]  in,
    output wire [OUT_WIDTH-1:0] out
);

    // Atribuir um valor COM SINAL a um vetor maior replica o bit de sinal.
    // (Evita a replicacao de tamanho zero que aconteceria com
    // {{(OUT_WIDTH-IN_WIDTH){in[IN_WIDTH-1]}}, in} quando as larguras sao iguais.)
    wire signed [IN_WIDTH-1:0] in_signed = in;
    assign out = in_signed;

endmodule
