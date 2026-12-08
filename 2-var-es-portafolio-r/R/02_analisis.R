# ======================================================================
# Análisis: VaR/ES (4 métodos) + backtesting (Kupiec, Christoffersen, Basilea)
# ======================================================================
source("R/funciones_riesgo.R")
tipo_png <- if (capabilities("cairo")) "cairo" else getOption("bitmapType")  # respaldo si no hay Cairo
dir.create("results", showWarnings = FALSE); dir.create("figures", showWarnings = FALSE)

# ---- Datos ----
precios <- read.csv("data/precios_simulados.csv", stringsAsFactors = FALSE)
precios$fecha <- as.Date(precios$fecha)
activos <- setdiff(names(precios), "fecha")
R <- rend_log(precios[, activos])
fechas_R <- precios$fecha[-1]
cat("Rendimientos:", nrow(R), "días,", ncol(R), "activos\n")

# ---- Portafolio: mismos valores de mercado del Proyecto 1 al 30-jun-2025 (MXN) ----
valores <- c(WALMEX = 443307.20, CEMEXCPO = 525376.00, MBONO34 = 1714658.40, USDMXN = 651969.50)
V <- sum(valores)                 # 3,335,311.10
w <- as.numeric(valores / V)
names(w) <- activos
cat(sprintf("Valor del portafolio: %s MXN\n", format(V, big.mark = ",", nsmall = 2)))
print(round(w, 4))

# ======================================================================
# A. VaR y ES con toda la muestra (1 día)
# ======================================================================
est <- data.frame()
for (alpha in c(0.95, 0.99)) {
  mc <- mc_var_es(R, w, V, alpha)
  est <- rbind(est, data.frame(
    nivel = alpha,
    metodo = c("Suma de VaR individuales (corr = 1)", "Normal con covarianzas",
               "Simulación histórica", "Monte Carlo normal"),
    VaR = c(var_suma(R, w, V, alpha), var_cov(R, w, V, alpha),
            var_hist(R, w, V, alpha), mc["VaR"]),
    ES  = c(NA, es_cov(R, w, V, alpha), es_hist(R, w, V, alpha), mc["ES"])))
}
est$VaR_pct <- 100 * est$VaR / V
est$ES_pct  <- 100 * est$ES / V
est[, c("VaR", "ES", "VaR_pct", "ES_pct")] <- round(est[, c("VaR", "ES", "VaR_pct", "ES_pct")], 2)
write.csv(est, "results/var_es_estatico.csv", row.names = FALSE)
cat("\n=== VaR y ES a 1 día (MXN) ===\n"); print(est, row.names = FALSE)

# Beneficio de la diversificación (95%)
b <- est[est$nivel == 0.95, ]
cat(sprintf("\nDiversificación (95%%): la suma de VaR individuales sobreestima el VaR con covarianzas en %.1f%%\n",
            100 * (b$VaR[1] / b$VaR[2] - 1)))

# ======================================================================
# B. Backtesting con ventana móvil de 250 días
# ======================================================================
W_ <- 250
rp <- rend_portafolio(R, w)             # rendimiento simple diario del portafolio
Tn <- length(rp)
idx <- (W_ + 1):Tn                      # días evaluados
Ln  <- -rp[idx]                         # pérdida realizada (fracción del valor)
sig_ewma <- sigma_ewma(rp)              # EWMA: sigma_t usa datos hasta t-1

bt <- data.frame()
exc_guardadas <- list()
for (alpha in c(0.95, 0.99)) {
  z <- qnorm(alpha)
  v_norm <- v_hist <- numeric(length(idx))
  for (k in seq_along(idx)) {
    t <- idx[k]
    ventana <- R[(t - W_):(t - 1), , drop = FALSE]
    v_norm[k] <- var_cov(ventana, w, 1, alpha)
    v_hist[k] <- var_hist(ventana, w, 1, alpha)
  }
  v_ewma <- z * sig_ewma[idx]
  for (met in c("Normal (cov, 250 d)", "Histórico (250 d)", "EWMA (lambda = 0.94)")) {
    v <- switch(met, "Normal (cov, 250 d)" = v_norm, "Histórico (250 d)" = v_hist, v_ewma)
    exc <- Ln > v
    N <- length(exc); x <- sum(exc)
    ku <- kupiec(x, N, 1 - alpha); ch <- christoffersen_ind(exc)
    ult250 <- sum(tail(exc, 250))
    bt <- rbind(bt, data.frame(
      nivel = alpha, metodo = met, dias = N, excepciones = x,
      tasa_obs_pct = round(100 * x / N, 2), tasa_esperada_pct = 100 * (1 - alpha),
      kupiec_p = round(ku["p_valor"], 4), christoffersen_p = round(ch["p_valor"], 4),
      exc_ultimos_250 = ult250,
      semaforo_basilea = if (alpha == 0.99) semaforo_basilea(ult250) else NA))
    exc_guardadas[[paste(alpha, met)]] <- list(v = v, exc = exc)
  }
}
rownames(bt) <- NULL
write.csv(bt, "results/backtesting.csv", row.names = FALSE)
cat("\n=== Backtesting (ventana de 250 días; ", length(idx), " días evaluados) ===\n", sep = ""); print(bt, row.names = FALSE)
cat("\nLectura: p < 0.05 en Kupiec = la tasa de excepciones NO es la esperada;\n",
    "         p < 0.05 en Christoffersen = las excepciones se AGRUPAN (el modelo reacciona tarde).\n", sep = "")

# ======================================================================
# C. Figuras
# ======================================================================
png("figures/01_precios_normalizados.png", width = 1000, height = 520, res = 120, type = tipo_png)
Pn <- sweep(as.matrix(precios[, activos]), 2, as.numeric(precios[1, activos]), `/`) * 100
matplot(precios$fecha, Pn, type = "l", lty = 1, lwd = 1.5, col = c("#1b9e77", "#d95f02", "#7570b3", "#e7298a"),
        xlab = "Fecha", ylab = "Precio (base 100)", main = "Precios simulados normalizados")
legend("topleft", activos, col = c("#1b9e77", "#d95f02", "#7570b3", "#e7298a"), lty = 1, lwd = 2, bty = "n", cex = 0.8)
dev.off()

png("figures/02_distribucion_perdidas.png", width = 1000, height = 520, res = 120, type = tipo_png)
L_mxn <- -rp * V
hist(L_mxn / 1000, breaks = 60, col = "grey85", border = "white",
     main = "Pérdidas diarias del portafolio (histograma)", xlab = "Pérdida (miles de MXN; negativa = ganancia)")
v99h <- est$VaR[est$nivel == 0.99 & est$metodo == "Simulación histórica"]
v99n <- est$VaR[est$nivel == 0.99 & est$metodo == "Normal con covarianzas"]
e99h <- est$ES[est$nivel == 0.99 & est$metodo == "Simulación histórica"]
abline(v = c(v99n, v99h, e99h) / 1000, col = c("#1b9e77", "#d95f02", "#e7298a"), lwd = 2, lty = c(2, 1, 1))
legend("topright", c("VaR 99% normal", "VaR 99% histórico", "ES 99% histórico"),
       col = c("#1b9e77", "#d95f02", "#e7298a"), lwd = 2, lty = c(2, 1, 1), bty = "n", cex = 0.85)
dev.off()

png("figures/03_backtesting_99.png", width = 1100, height = 560, res = 120, type = tipo_png)
b1 <- exc_guardadas[["0.99 Histórico (250 d)"]]; b2 <- exc_guardadas[["0.99 EWMA (lambda = 0.94)"]]
yl <- range(100 * c(Ln, b1$v, b2$v)) * c(1, 1.15)
plot(fechas_R[idx], 100 * Ln, type = "h", col = "grey70", ylim = yl, xlab = "Fecha", ylab = "Pérdida diaria (% del portafolio)",
     main = "Backtesting VaR 99%: pérdidas vs. VaR")
lines(fechas_R[idx], 100 * b1$v, col = "#d95f02", lwd = 1.5)
lines(fechas_R[idx], 100 * b2$v, col = "#1b9e77", lwd = 1.5)
points(fechas_R[idx][b1$exc], 100 * Ln[b1$exc], pch = 19, col = "#d95f02", cex = 0.9)
points(fechas_R[idx][b2$exc], 100 * Ln[b2$exc], pch = 1, col = "#1b9e77", cex = 1.4, lwd = 2)
legend("bottomright", c("VaR histórico 250 d", "VaR EWMA", "Excepción histórico", "Excepción EWMA"),
       col = c("#d95f02", "#1b9e77", "#d95f02", "#1b9e77"), lty = c(1, 1, NA, NA), pch = c(NA, NA, 19, 1), bty = "n", cex = 0.8)
dev.off()

png("figures/04_comparacion_metodos.png", width = 1000, height = 520, res = 120, type = tipo_png)
tab <- xtabs(VaR_pct ~ nivel + metodo, est)
op <- par(mar = c(4, 4, 3, 1))
bp <- barplot(tab, beside = TRUE, col = c("#9ecae1", "#3182bd"), las = 1, cex.names = 0.7,
              names.arg = sub(" \\(", "\n(", sub(" con ", "\ncon ", colnames(tab))),
              ylab = "VaR a 1 día (% del portafolio)", main = "VaR por método y nivel de confianza")
legend("topleft", c("95%", "99%"), fill = c("#9ecae1", "#3182bd"), bty = "n")
par(op); dev.off()
cat("\nFiguras guardadas en figures/\n")
