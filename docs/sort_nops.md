# Nota: `sort_nops.asm` (citado no relatório, não incluído)

O relatório final (tabelas de variantes e comparação software × hardware) cita um
programa `sort_nops.asm` e um script `gerar_binario.py`. Esses arquivos não foram
preservados, por isso **não fazem parte deste repositório**.

## O que é

É o mesmo `sort.asm` com instruções `nop` inseridas para que um pipeline **sem**
encaminhamento, stall e descarte funcione, isto é, para resolver os hazards por software.

## Por que importa

É a linha de base da comparação do relatório: resolver hazards no software custa
70 instruções (37 delas `nop`) e **352 ciclos** no monociclo e **377 ciclos** no
pipeline sem tratamento, contra **195 ciclos** no pipeline com o hardware de tratamento.

## Conferência

Aplicando as regras descritas no relatório, um programa equivalente reproduz 70
instruções, 37 `nop` e 352/377 ciclos, e as variantes da tabela de ablação (sem
encaminhamento, sem stall, sem flush) dão os vetores finais do relatório. Esse
programa não é material original do projeto e por isso não foi incluído.
