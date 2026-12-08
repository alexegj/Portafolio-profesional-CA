# ======================================================================
# Genera 20,000 solicitudes de crédito personal SIMULADAS con incumplimiento.
# El incumplimiento se genera con un modelo logístico CONOCIDO (parámetros verdaderos),
# lo que permite verificar si el modelo estimado los recupera.
# Es reproducible (set.seed). Para usar datos reales, ver README.
# ======================================================================
set.seed(2026)
n <- 20000

edad                 <- pmin(pmax(round(rnorm(n, 40, 10)), 21), 70)
ingreso_mensual      <- round(rlnorm(n, log(15000), 0.55))                  # MXN
antiguedad_laboral   <- pmin(round(rgamma(n, 2, 0.35)), edad - 18)          # años
relacion_deuda_ingreso <- round(rbeta(n, 2, 5), 3)                          # deuda mensual / ingreso, 0 a 1
atrasos_previos      <- pmin(rpois(n, 0.4), 5)
utilizacion_tarjeta  <- round(rbeta(n, 2, 3), 3)                            # saldo / límite, 0 a 1
vivienda_propia      <- rbinom(n, 1, 0.45)
plazo_meses          <- sample(c(12, 24, 36, 48), n, replace = TRUE, prob = c(.25, .35, .25, .15))
num_dependientes     <- rpois(n, 1.2)                                       # SIN efecto real (control)
monto_credito        <- round(ingreso_mensual * runif(n, 1.5, 8), -2)       # MXN

# ---- Parámetros verdaderos (en escala logit) ----
beta <- c(edad = -0.025, log_ingreso = -0.60, antiguedad_laboral = -0.04,
          relacion_deuda_ingreso = 2.2, atrasos_previos = 0.55,
          utilizacion_tarjeta = 1.1, vivienda_propia = -0.35, plazo_meses = 0.012,
          num_dependientes = 0)
eta <- beta["edad"] * (edad - 40) + beta["log_ingreso"] * log(ingreso_mensual / 15000) +
  beta["antiguedad_laboral"] * antiguedad_laboral + beta["relacion_deuda_ingreso"] * relacion_deuda_ingreso +
  beta["atrasos_previos"] * atrasos_previos + beta["utilizacion_tarjeta"] * utilizacion_tarjeta +
  beta["vivienda_propia"] * vivienda_propia + beta["plazo_meses"] * (plazo_meses - 24) +
  beta["num_dependientes"] * num_dependientes

# Se calibra el intercepto para que la tasa de incumplimiento sea 8 %
b0 <- uniroot(function(b) mean(plogis(b + eta)) - 0.08, c(-10, 5))$root
incumplimiento <- rbinom(n, 1, plogis(b0 + eta))

datos <- data.frame(id_solicitud = seq_len(n), edad, ingreso_mensual, antiguedad_laboral,
                    relacion_deuda_ingreso, atrasos_previos, utilizacion_tarjeta, vivienda_propia,
                    plazo_meses, num_dependientes, monto_credito, incumplimiento)
dir.create("data", showWarnings = FALSE)
write.csv(datos, "data/solicitudes_credito_simulado.csv", row.names = FALSE)

# Parámetros verdaderos EN LA ESCALA DEL MODELO AJUSTADO (para compararlos con las estimaciones):
# el modelo ajustado usa edad, log(ingreso), etc. sin centrar, así que el intercepto se reexpresa.
b0_modelo <- unname(b0 - beta["edad"] * 40 - beta["log_ingreso"] * log(15000) - beta["plazo_meses"] * 24)
verdaderos <- data.frame(termino = c("(Intercept)", "edad", "log(ingreso_mensual)", "antiguedad_laboral",
                                     "relacion_deuda_ingreso", "atrasos_previos", "utilizacion_tarjeta",
                                     "vivienda_propia", "plazo_meses", "num_dependientes"),
                         valor_verdadero = round(c(b0_modelo, beta), 5))
write.csv(verdaderos, "data/parametros_verdaderos.csv", row.names = FALSE)
cat(sprintf("Solicitudes simuladas: %d | tasa de incumplimiento: %.2f%% -> data/solicitudes_credito_simulado.csv\n",
            n, 100 * mean(incumplimiento)))
