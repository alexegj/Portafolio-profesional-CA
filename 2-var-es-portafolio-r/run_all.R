args <- commandArgs(trailingOnly = FALSE)
f <- sub("--file=", "", args[grep("--file=", args)])
if (length(f)) setwd(dirname(normalizePath(f)))      # rutas relativas a la raíz del repo
invisible(try(Sys.setlocale("LC_ALL", "C.UTF-8"), silent = TRUE))   # acentos correctos en cualquier sistema
options(encoding = "UTF-8")
if ("--sin-simular" %in% commandArgs(trailingOnly = TRUE)) {
  cat("##### 1/3 Se usan los datos que ya están en data/precios_simulados.csv #####\n")
} else {
  cat("##### 1/3 Generando datos simulados #####\n"); source("R/01_generar_datos.R", encoding = "UTF-8")
}
cat("\n##### 2/3 Análisis de VaR / ES y backtesting #####\n"); source("R/02_analisis.R", encoding = "UTF-8")
cat("\n##### 3/3 Pruebas automáticas #####\n");     source("tests/pruebas.R", encoding = "UTF-8")
