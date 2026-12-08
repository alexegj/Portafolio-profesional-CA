# Pruebas automáticas: si algo falla, el script se detiene con un mensaje claro.
source("R/funciones_riesgo.R")
ok <- function(cond, msg) { stopifnot(cond); cat("  OK -", msg, "\n") }

# 1. Kupiec: si las excepciones observadas = esperadas, LR = 0 y p = 1
k <- kupiec(x = 5, N = 100, p = 0.05); ok(abs(k["LR"]) < 1e-12 && abs(k["p_valor"] - 1) < 1e-12, "Kupiec con tasa exacta da LR = 0")
# 2. Kupiec detecta demasiadas excepciones (30 de 250 al 99%)
ok(kupiec(30, 250, 0.01)["p_valor"] < 0.001, "Kupiec rechaza 30 excepciones en 250 días al 99%")
# 3. Christoffersen: excepciones muy agrupadas se rechazan; muy repartidas no
agr <- c(rep(0, 100), rep(1, 10), rep(0, 100), rep(1, 10), rep(0, 80))
rep_ <- rep(c(rep(0, 19), 1), 10)
ok(christoffersen_ind(agr)["p_valor"] < 0.01, "Christoffersen rechaza excepciones agrupadas")
ok(christoffersen_ind(rep_)["p_valor"] > 0.05, "Christoffersen no rechaza excepciones repartidas")
# 4. Semáforo de Basilea
ok(semaforo_basilea(4) == "verde" && semaforo_basilea(5) == "amarillo" && semaforo_basilea(10) == "rojo", "Semáforo de Basilea")
# 5. Propiedades del VaR con datos reales del proyecto
P <- read.csv("data/precios_simulados.csv"); R <- rend_log(P[, -1])
w <- c(0.1329, 0.1575, 0.5141, 0.1955); w <- w / sum(w); V <- 1e6
ok(var_cov(R, w, V, 0.95) <= var_suma(R, w, V, 0.95) + 1e-9, "VaR con covarianzas <= suma de VaR individuales (diversificación)")
ok(es_cov(R, w, V, 0.99) > var_cov(R, w, V, 0.99), "ES normal > VaR normal")
ok(es_hist(R, w, V, 0.99) >= var_hist(R, w, V, 0.99), "ES histórico >= VaR histórico")
ok(var_cov(R, w, V, 0.99) > var_cov(R, w, V, 0.95), "VaR 99% > VaR 95%")
mc <- mc_var_es(R, w, V, 0.95)
ok(abs(mc["VaR"] / var_cov(R, w, V, 0.95) - 1) < 0.03, "Monte Carlo coincide con el VaR normal (tolerancia 3%)")
# 6. Si hay un solo activo, 'suma' y 'covarianzas' coinciden
R1 <- R[, 1, drop = FALSE]
ok(abs(var_suma(R1, 1, V, 0.95) - var_cov(R1, 1, V, 0.95)) < 1e-6, "Con un solo activo, suma = covarianzas")
cat("Todas las pruebas pasaron.\n")
