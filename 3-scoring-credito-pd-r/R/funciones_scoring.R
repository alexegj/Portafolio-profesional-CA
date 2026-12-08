# ======================================================================
# Funciones de scoring de crédito (solo R base, sin paquetes externos)
# Convención: y = 1 es INCUMPLIMIENTO (malo); y = 0 es buen pagador.
# ======================================================================

# AUC por la relación con la prueba de Mann-Whitney: P(score_malo > score_bueno)
# (los empates reciben rango promedio, lo que equivale a contarlos como 1/2)
auc <- function(score, y) {
  r  <- rank(score)
  n1 <- sum(y == 1); n0 <- sum(y == 0)
  (sum(r[y == 1]) - n1 * (n1 + 1) / 2) / (n1 * n0)
}

# Coeficiente de Gini = 2 * AUC - 1
gini <- function(score, y) 2 * auc(score, y) - 1

# Estadístico KS: máxima distancia entre las distribuciones acumuladas de malos y buenos
ks <- function(score, y) {
  pts <- sort(unique(score))
  Fm <- ecdf(score[y == 1])(pts); Fb <- ecdf(score[y == 0])(pts)
  max(abs(Fm - Fb))
}

# Puntaje de Brier: error cuadrático medio de las probabilidades (menor = mejor)
brier <- function(p, y) mean((p - y)^2)

# Curva ROC: devuelve tasa de falsos positivos y de verdaderos positivos
roc_curva <- function(score, y) {
  u <- sort(unique(score), decreasing = TRUE)
  tpr <- sapply(u, function(t) mean(score[y == 1] >= t))
  fpr <- sapply(u, function(t) mean(score[y == 0] >= t))
  data.frame(umbral = c(Inf, u), fpr = c(0, fpr), tpr = c(0, tpr))
}

# Umbral que maximiza el índice de Youden (sensibilidad + especificidad - 1)
umbral_youden <- function(p, y) {
  rc <- roc_curva(p, y)
  rc$umbral[which.max(rc$tpr - rc$fpr)]
}

# Matriz de confusión y métricas para un umbral
metricas_umbral <- function(p, y, umbral) {
  pred <- as.integer(p >= umbral)
  tp <- sum(pred == 1 & y == 1); fp <- sum(pred == 1 & y == 0)
  fn <- sum(pred == 0 & y == 1); tn <- sum(pred == 0 & y == 0)
  c(umbral = umbral, VP = tp, FP = fp, FN = fn, VN = tn,
    sensibilidad = tp / (tp + fn), especificidad = tn / (tn + fp),
    precision = tp / max(tp + fp, 1), exactitud = (tp + tn) / length(y))
}

# Información de valor (IV) y peso de la evidencia (WOE) de una variable numérica,
# agrupada en 'bins' cuantiles.  WOE_k = ln(%buenos_k / %malos_k);  IV = sum (%buenos-%malos)*WOE
iv_variable <- function(x, y, bins = 5) {
  cortes <- unique(quantile(x, probs = seq(0, 1, length.out = bins + 1), na.rm = TRUE))
  g <- cut(x, breaks = cortes, include.lowest = TRUE)
  tab <- table(g, y)
  malos <- tab[, "1"]; buenos <- tab[, "0"]
  pm <- (malos + 0.5) / (sum(malos) + 0.5 * length(malos))     # suavizado para evitar log(0)
  pb <- (buenos + 0.5) / (sum(buenos) + 0.5 * length(buenos))
  woe <- log(pb / pm)
  data.frame(grupo = names(malos), buenos = as.integer(buenos), malos = as.integer(malos),
             tasa_malos = as.numeric(malos / (malos + buenos)), woe = as.numeric(woe),
             iv_parcial = as.numeric((pb - pm) * woe), row.names = NULL)
}

# Escalamiento a puntaje (scorecard):  Score = Offset + Factor * ln(odds_buenos)
#   Factor = PDO / ln(2);  Offset = puntaje_base - Factor * ln(odds_base)
#   PDO = puntos que duplican las probabilidades buenos:malos
parametros_score <- function(puntaje_base = 600, odds_base = 50, pdo = 20) {
  factor <- pdo / log(2)
  list(factor = factor, offset = puntaje_base - factor * log(odds_base), pdo = pdo)
}
pd_a_score <- function(pd, par) par$offset + par$factor * log((1 - pd) / pd)
score_a_pd <- function(score, par) 1 / (1 + exp((score - par$offset) / par$factor))

# Escala maestra de calificaciones (misma tabla de PD del Proyecto 1 - SQL)
escala <- data.frame(calificacion = c("AA", "A", "BBB", "BB", "B", "CCC"),
                     pd = c(0.001, 0.003, 0.01, 0.035, 0.09, 0.25))
# Cada PD se asigna a la calificación más cercana en escala logarítmica
asignar_calificacion <- function(pd) {
  cortes <- sqrt(escala$pd[-nrow(escala)] * escala$pd[-1])    # medias geométricas
  escala$calificacion[findInterval(pd, cortes) + 1]
}
