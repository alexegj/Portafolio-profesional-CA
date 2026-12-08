# ======================================================================
# Modelo de scoring de crédito: regresión logística, validación, scorecard,
# escala de calificaciones y pérdida esperada.
# ======================================================================
source("R/funciones_scoring.R", encoding = "UTF-8")
tipo_png <- if (capabilities("cairo")) "cairo" else getOption("bitmapType")
dir.create("results", showWarnings = FALSE); dir.create("figures", showWarnings = FALSE)
set.seed(42)

datos <- read.csv("data/solicitudes_credito_simulado.csv")
stopifnot(!anyNA(datos), all(datos$incumplimiento %in% 0:1))
cat(sprintf("Solicitudes: %d | incumplimientos: %d (%.2f%%)\n", nrow(datos), sum(datos$incumplimiento),
            100 * mean(datos$incumplimiento)))

# ---- 1. Partición entrenamiento (70 %) / prueba (30 %), estratificada por incumplimiento ----
idx_train <- unlist(lapply(split(seq_len(nrow(datos)), datos$incumplimiento),
                           function(i) sample(i, round(0.7 * length(i)))))
train <- datos[idx_train, ]; test <- datos[-idx_train, ]
cat(sprintf("Entrenamiento: %d (%.2f%% malos) | Prueba: %d (%.2f%% malos)\n",
            nrow(train), 100 * mean(train$incumplimiento), nrow(test), 100 * mean(test$incumplimiento)))

# ---- 2. Poder predictivo univariado: Information Value ----
vars_num <- c("edad", "ingreso_mensual", "antiguedad_laboral", "relacion_deuda_ingreso", "atrasos_previos",
              "utilizacion_tarjeta", "plazo_meses", "num_dependientes", "vivienda_propia")
iv <- do.call(rbind, lapply(vars_num, function(v) {
  b <- if (v %in% c("atrasos_previos", "vivienda_propia", "plazo_meses", "num_dependientes")) 3 else 5
  t <- iv_variable(train[[v]] + runif(nrow(train), 0, 1e-6), train$incumplimiento, bins = b)  # desempata cuantiles
  data.frame(variable = v, IV = round(sum(t$iv_parcial), 4))
}))
iv$fuerza <- cut(iv$IV, c(-Inf, 0.02, 0.1, 0.3, 0.5, Inf),
                 labels = c("inútil", "débil", "media", "fuerte", "sospechosa"))
iv <- iv[order(-iv$IV), ]
write.csv(iv, "results/information_value.csv", row.names = FALSE)
cat("\n=== Information Value (entrenamiento) ===\n"); print(iv, row.names = FALSE)

# ---- 3. Regresión logística (entrenamiento) ----
formula_m <- incumplimiento ~ edad + log(ingreso_mensual) + antiguedad_laboral + relacion_deuda_ingreso +
  atrasos_previos + utilizacion_tarjeta + vivienda_propia + plazo_meses + num_dependientes
m <- glm(formula_m, data = train, family = binomial())
sm <- summary(m)$coefficients
hay_verdad <- file.exists("data/parametros_verdaderos.csv")   # solo existe con datos simulados
verd <- if (hay_verdad) read.csv("data/parametros_verdaderos.csv") else NULL
coef_tab <- data.frame(termino = rownames(sm),
                       estimado = sm[, 1], error_est = sm[, 2], z = sm[, 3], p_valor = sm[, 4],
                       odds_ratio = exp(sm[, 1]),
                       or_ic95_inf = exp(sm[, 1] - 1.96 * sm[, 2]), or_ic95_sup = exp(sm[, 1] + 1.96 * sm[, 2]),
                       row.names = NULL)
if (hay_verdad) {
  coef_tab <- merge(coef_tab, verd, by = "termino", sort = FALSE)
  coef_tab$z_vs_verdadero <- (coef_tab$estimado - coef_tab$valor_verdadero) / coef_tab$error_est
}
num <- sapply(coef_tab, is.numeric); coef_tab[num] <- round(coef_tab[num], 4)
write.csv(coef_tab, "results/coeficientes_modelo.csv", row.names = FALSE)
cat("\n=== Coeficientes (logit) y odds ratios ===\n")
print(coef_tab[, intersect(c("termino", "estimado", "error_est", "p_valor", "odds_ratio", "valor_verdadero"), names(coef_tab))], row.names = FALSE)
cat(sprintf("\nDesvianza nula: %.1f | residual: %.1f | AIC: %.1f\n", m$null.deviance, m$deviance, AIC(m)))

# ---- 4. Evaluación en la muestra de PRUEBA ----
p_test  <- predict(m, newdata = test, type = "response")
p_train <- predict(m, type = "response")
m_base  <- glm(incumplimiento ~ atrasos_previos, data = train, family = binomial())   # referencia simple
p_base  <- predict(m_base, newdata = test, type = "response")

# Techo teórico: AUC que tendría un modelo que conociera los parámetros verdaderos (solo posible por ser datos simulados)
if (hay_verdad) {
X_test <- model.matrix(formula_m, test)
p_oraculo <- as.numeric(plogis(X_test %*% verd$valor_verdadero[match(colnames(X_test), verd$termino)]))
cat(sprintf("AUC del modelo 'oráculo' (parámetros verdaderos) en prueba: %.4f  <- techo alcanzable con estas variables\n",
            auc(p_oraculo, test$incumplimiento)))
}

# IC 95% del AUC por bootstrap
auc_boot <- replicate(500, { i <- sample(nrow(test), replace = TRUE); auc(p_test[i], test$incumplimiento[i]) })
metr <- data.frame(
  modelo = c("Completo", "Solo atrasos previos"),
  AUC = c(auc(p_test, test$incumplimiento), auc(p_base, test$incumplimiento)),
  Gini = c(gini(p_test, test$incumplimiento), gini(p_base, test$incumplimiento)),
  KS = c(ks(p_test, test$incumplimiento), ks(p_base, test$incumplimiento)),
  Brier = c(brier(p_test, test$incumplimiento), brier(p_base, test$incumplimiento)))
metr$AUC_ic95 <- c(sprintf("[%.3f, %.3f]", quantile(auc_boot, 0.025), quantile(auc_boot, 0.975)), NA)
num <- sapply(metr, is.numeric); metr[num] <- round(metr[num], 4)
write.csv(metr, "results/metricas_prueba.csv", row.names = FALSE)
cat("\n=== Métricas en prueba ===\n"); print(metr, row.names = FALSE)
cat(sprintf("AUC en entrenamiento: %.4f (comparar con prueba para detectar sobreajuste)\n",
            auc(p_train, train$incumplimiento)))

u <- umbral_youden(p_train, train$incumplimiento)
conf <- metricas_umbral(p_test, test$incumplimiento, u)
write.csv(data.frame(metrica = names(conf), valor = round(conf, 4)), "results/confusion_prueba.csv", row.names = FALSE)
cat(sprintf("\nUmbral de Youden (elegido en entrenamiento): PD >= %.4f\n", u)); print(round(conf, 4))

# Calibración por deciles de PD predicha
dec <- cut(p_test, quantile(p_test, 0:10 / 10), include.lowest = TRUE, labels = 1:10)
calib <- data.frame(decil = 1:10, n = as.integer(table(dec)),
                    pd_media_predicha = tapply(p_test, dec, mean), tasa_observada = tapply(test$incumplimiento, dec, mean))
calib[, 3:4] <- round(calib[, 3:4], 4)
write.csv(calib, "results/calibracion_deciles.csv", row.names = FALSE)
cat("\n=== Calibración por deciles (prueba) ===\n"); print(calib, row.names = FALSE)

# ---- 5. Scorecard: PD -> puntaje ----
par <- parametros_score(puntaje_base = 600, odds_base = 50, pdo = 20)
score_test <- pd_a_score(p_test, par)
cat(sprintf("\nScorecard: Factor = %.4f | Offset = %.4f | puntaje 600 <=> odds 50:1 (PD = %.2f%%) | +20 puntos duplican las odds\n",
            par$factor, par$offset, 100 * score_a_pd(600, par)))
cat(sprintf("Puntaje en prueba: mín %.0f | mediana %.0f | máx %.0f\n", min(score_test), median(score_test), max(score_test)))

# ---- 6. Escala de calificaciones y pérdida esperada (enlace con el Proyecto 1) ----
LGD <- 0.45
test$pd <- p_test; test$calif <- factor(asignar_calificacion(p_test), levels = escala$calificacion)
test$EL_modelo <- test$pd * LGD * test$monto_credito            # PD x LGD x EAD (EAD = monto)
test$perdida_real <- test$incumplimiento * LGD * test$monto_credito
rating <- do.call(rbind, lapply(levels(test$calif), function(r) {
  s <- test[test$calif == r, ]
  data.frame(calificacion = r, pd_tabla_proyecto1 = escala$pd[escala$calificacion == r], solicitudes = nrow(s),
             pd_media_modelo = if (nrow(s)) mean(s$pd) else NA,
             tasa_incumplimiento_obs = if (nrow(s)) mean(s$incumplimiento) else NA)
}))
rating[, c("pd_media_modelo", "tasa_incumplimiento_obs")] <- round(rating[, c("pd_media_modelo", "tasa_incumplimiento_obs")], 4)
write.csv(rating, "results/escala_calificaciones.csv", row.names = FALSE)
cat("\n=== Escala de calificaciones (misma tabla de PD del Proyecto 1) ===\n"); print(rating, row.names = FALSE)

el <- data.frame(EAD_total = sum(test$monto_credito), perdida_esperada_modelo = sum(test$EL_modelo),
                 perdida_realizada = sum(test$perdida_real))
el$razon_esperada_real <- el$perdida_esperada_modelo / el$perdida_realizada
write.csv(round(el, 4), "results/perdida_esperada_vs_real.csv", row.names = FALSE)
cat(sprintf("\nPérdida esperada (PD x LGD x EAD) = MXN %s | pérdida realizada = MXN %s | razón = %.3f\n",
            format(round(el$perdida_esperada_modelo), big.mark = ","), format(round(el$perdida_realizada), big.mark = ","),
            el$razon_esperada_real))

# ======================================================================
# Figuras
# ======================================================================
png("figures/01_curva_roc.png", width = 700, height = 640, res = 120, type = tipo_png)
r1 <- roc_curva(p_test, test$incumplimiento); r2 <- roc_curva(p_base, test$incumplimiento)
plot(r1$fpr, r1$tpr, type = "l", lwd = 2, col = "#1b9e77", xlab = "Tasa de falsos positivos (1 - especificidad)",
     ylab = "Tasa de verdaderos positivos (sensibilidad)", main = "Curva ROC en la muestra de prueba")
lines(r2$fpr, r2$tpr, lwd = 2, col = "#d95f02"); abline(0, 1, lty = 2, col = "grey50")
legend("bottomright", c(sprintf("Completo (AUC = %.3f)", metr$AUC[1]), sprintf("Solo atrasos (AUC = %.3f)", metr$AUC[2]), "Azar"),
       col = c("#1b9e77", "#d95f02", "grey50"), lwd = c(2, 2, 1), lty = c(1, 1, 2), bty = "n")
dev.off()

png("figures/02_calibracion.png", width = 700, height = 640, res = 120, type = tipo_png)
lim <- c(0, max(calib$pd_media_predicha, calib$tasa_observada) * 1.05)
plot(calib$pd_media_predicha, calib$tasa_observada, pch = 19, col = "#3182bd", cex = 1.3, xlim = lim, ylim = lim,
     xlab = "PD media predicha (por decil)", ylab = "Tasa de incumplimiento observada",
     main = "Calibración por deciles (prueba)")
abline(0, 1, lty = 2, col = "grey50")
text(calib$pd_media_predicha, calib$tasa_observada, calib$decil, pos = 3, cex = 0.7)
dev.off()

png("figures/03_distribucion_score.png", width = 900, height = 560, res = 120, type = tipo_png)
br <- seq(floor(min(score_test) / 10) * 10, ceiling(max(score_test) / 10) * 10, by = 10)
hb <- hist(score_test[test$incumplimiento == 0], breaks = br, plot = FALSE)
hm <- hist(score_test[test$incumplimiento == 1], breaks = br, plot = FALSE)
barplot(rbind(hb$density, hm$density), beside = TRUE, names.arg = hb$mids, col = c("#9ecae1", "#e6550d"),
        border = NA, xlab = "Puntaje (a mayor puntaje, menor riesgo)", ylab = "Densidad",
        main = "Distribución del puntaje: buenos vs. malos (prueba)")
legend("topright", c("Buenos pagadores", "Incumplimientos"), fill = c("#9ecae1", "#e6550d"), bty = "n")
dev.off()

png("figures/04_escala_calificaciones.png", width = 800, height = 560, res = 120, type = tipo_png)
ok_r <- rating$solicitudes > 0
mat <- rbind(rating$pd_tabla_proyecto1[ok_r], rating$tasa_incumplimiento_obs[ok_r]) * 100
barplot(mat, beside = TRUE, names.arg = rating$calificacion[ok_r], col = c("grey70", "#3182bd"),
        xlab = "Calificación", ylab = "PD / tasa de incumplimiento (%)",
        main = "PD de la tabla (Proyecto 1) vs. incumplimiento observado")
legend("topleft", c("PD de la tabla", "Tasa observada en prueba"), fill = c("grey70", "#3182bd"), bty = "n")
dev.off()
cat("\nFiguras guardadas en figures/\n")
