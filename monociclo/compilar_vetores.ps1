# Compila um .sof por vetor guardado em programas/ e salva como
# output_files/vetor_<pasta>.sof, para gravar depois no Programmer
# (Change File... -> Start) sem recompilar.
#
# Uso (PowerShell, na pasta do projeto, com o Quartus fechado):
#   powershell -ExecutionPolicy Bypass -File compilar_vetores.ps1
#
# O INSTR_INIT_FILE de rtl/de10lite_top_monociclo.v e' trocado
# temporariamente para cada vetor e restaurado no final.

$top = "rtl\de10lite_top_monociclo.v"
$original = Get-Content $top -Raw
$vetores = Get-ChildItem programas -Directory | Where-Object { $_.Name -match '^[0-9_]+$' }

try {
    foreach ($v in $vetores.Name) {
        ($original -replace 'programas/[0-9A-Za-z_]+/sort_program\.bin', "programas/$v/sort_program.bin") |
            Set-Content $top -NoNewline
        Write-Host "=== Compilando $v ==="
        quartus_sh --flow compile mips_monociclo | Select-String "Full Compilation was"
        Copy-Item output_files\mips_monociclo.sof "output_files\vetor_$v.sof" -Force
    }
}
finally {
    Set-Content $top $original -NoNewline
}

Write-Host "Pronto! Arquivos gerados:"
Get-ChildItem output_files\vetor_*.sof | Select-Object Name
