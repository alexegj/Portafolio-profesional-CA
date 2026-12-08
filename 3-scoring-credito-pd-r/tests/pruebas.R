# Pruebas automáticas: si algo falla, el script se detiene con un mensaje claro.
source("R/funciones_scoring.R", encoding = "UTF-8")
ok <- function(cond, msg) { stopifnot(cond); cat("  OK -", msg, "\n") }

# 1. AUC con casos de respuesta conocida
ok(auc(c(1, 2, 3, 4), c(0, 0, 1, 1)) == 1, "AUC = 1 con separación perfecta")
ok(auc(c(4, 3, 2, 1), c(0, 0, 1, 1)) == 0, "AUC = 0 con ordenamiento invertido")
ok(auc(c(1, 1, 1, 1), c(0, 0, 1, 1)) == 0.5, "AUC = 0.5 con empates totales")
# 2. AUC por rangos = conteo directo de pares (con empates como 1/2)
set.seed(1); s <- round(rnorm(300), 1); y <- rbinom(300, 1, 0.3)
pares <- outer(s[y == 1], s[y == 0], function(a, b) (a > b) + 0.5 * (a == b))
ok(abs(auc(s, y) - mean(pares)) < 1e-12, "AUC por rangos coincide con el conteo directo de pares")
# 3. AUC = área bajo la curva ROC (dos implementaciones independientes)
rc <- roc_curva(s, y); area <- sum(diff(rc$fpr) * (head(rc$tpr, -1) + tail(rc$tpr, -1)) / 2)
ok(abs(area - auc(s, y)) < 1e-9, "Área trapezoidal de la curva ROC = AUC")
# 4. Puntaje aleatorio ~ 0.5
set.seed(2); ok(abs(auc(rnorm(5000), rbinom(5000, 1, 0.1)) - 0.5) < 0.04, "AUC de un puntaje aleatorio ≈ 0.5")
# 5. KS
ok(ks(c(1, 2, 3, 4), c(0, 0, 1, 1)) == 1, "KS = 1 con separación perfecta")
ok(ks(c(1, 2, 1, 2), c(0, 0, 1, 1)) == 0, "KS = 0 con distribuciones idénticas")
# 6. Escalamiento a puntaje: 600 en odds 50:1 y +20 puntos al duplicar las odds
par <- parametros_score(600, 50, 20)
ok(abs(pd_a_score(1 / 51, par) - 600) < 1e-9, "Puntaje 600 <=> odds 50:1")
pd_b <- 1 / 51; odds2 <- 100; pd_2 <- 1 / (1 + odds2)
ok(abs(pd_a_score(pd_2, par) - pd_a_score(pd_b, par) - 20) < 1e-9, "Duplicar las odds suma exactamente 20 puntos (PDO)")
ok(all(abs(score_a_pd(pd_a_score(c(0.01, 0.1, 0.4), par), par) - c(0.01, 0.1, 0.4)) < 1e-12), "score_a_pd es la inversa de pd_a_score")
# 7. Escala de calificaciones
ok(all(asignar_calificacion(c(0.0001, 0.001, 0.003, 0.01, 0.035, 0.09, 0.25, 0.9)) ==
       c("AA", "AA", "A", "BBB", "BB", "B", "CCC", "CCC")), "Asignación de calificaciones por PD")
# 8. IV de una variable sin relación con y es casi cero
set.seed(3); ok(sum(iv_variable(rnorm(5000), rbinom(5000, 1, 0.1))$iv_parcial) < 0.02, "IV de una variable irrelevante < 0.02")

# 9. Con los datos del proyecto
d <- read.csv("data/solicitudes_credito_simulado.csv")
ok(!anyNA(d) && nrow(d) >= 1000, "Datos completos, sin valores faltantes")
m <- glm(incumplimiento ~ edad + log(ingreso_mensual) + antiguedad_laboral + relacion_deuda_ingreso + atrasos_previos +
           utilizacion_tarjeta + vivienda_propia + plazo_meses + num_dependientes, data = d, family = binomial())
ok(abs(mean(fitted(m)) - mean(d$incumplimiento)) < 1e-8, "Propiedad de la regresión logística: media de PD ajustada = tasa observada")
if (file.exists("data/parametros_verdaderos.csv")) {      # solo aplica con datos simulados
  verd <- read.csv("data/parametros_verdaderos.csv")
  cf <- summary(m)$coefficients; v <- verd$valor_verdadero[match(rownames(cf), verd$termino)]
  z <- (cf[, 1] - v) / cf[, 2]
  ok(all(abs(z) < 3.5), sprintf("Los 10 parámetros verdaderos se recuperan (|z| máx = %.2f); dentro del IC 95%%: %d de 10", max(abs(z)), sum(abs(z) < 1.96)))
  ok(all(cf[c("atrasos_previos", "relacion_deuda_ingreso", "utilizacion_tarjeta", "plazo_meses"), 1] > 0) &&
     all(cf[c("log(ingreso_mensual)", "vivienda_propia"), 1] < 0), "Signos de los coeficientes acordes con la teoría")
}
cat("Todas las pruebas pasaron.\n")
