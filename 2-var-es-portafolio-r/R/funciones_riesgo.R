# ======================================================================
# Funciones de riesgo de mercado (solo R base, sin paquetes externos)
# Convención: la PÉRDIDA es positiva; VaR y ES se reportan como pérdida (> 0).
# ======================================================================

# Rendimientos logarítmicos de una matriz de precios (filas = días)
rend_log <- function(P) {
  P <- as.matrix(P)
  diff(log(P))
}

# Rendimiento simple del portafolio a partir de rendimientos logarítmicos de cada activo.
# Con pesos constantes (rebalanceo diario): r_p = sum_i w_i * (exp(r_i) - 1)
rend_portafolio <- function(R, w) {
  as.numeric((exp(as.matrix(R)) - 1) %*% w)
}

# ---- 1. VaR paramétrico: suma de VaR individuales (método del Proyecto 1) ----
# Equivale a suponer correlación = 1 entre todos los activos (cota superior).
var_suma <- function(R, w, V, alpha) {
  z <- qnorm(alpha)
  sum(V * w * z * apply(R, 2, sd))
}

# ---- 2. VaR paramétrico con matriz de covarianzas (delta-normal, media cero) ----
var_cov <- function(R, w, V, alpha) {
  z <- qnorm(alpha)
  sigma_p <- sqrt(as.numeric(t(w) %*% cov(R) %*% w))
  V * z * sigma_p
}
# ES normal: sigma * phi(z) / (1 - alpha)
es_cov <- function(R, w, V, alpha) {
  z <- qnorm(alpha)
  sigma_p <- sqrt(as.numeric(t(w) %*% cov(R) %*% w))
  V * sigma_p * dnorm(z) / (1 - alpha)
}

# ---- 3. Simulación histórica ----
var_hist <- function(R, w, V, alpha) {
  L <- -rend_portafolio(R, w)
  V * as.numeric(quantile(L, alpha, type = 7))
}
es_hist <- function(R, w, V, alpha) {
  L <- -rend_portafolio(R, w)
  q <- quantile(L, alpha, type = 7)
  V * mean(L[L >= q])
}

# ---- 4. Monte Carlo (normal multivariada con la covarianza muestral) ----
# Se simula X = Z %*% chol(Sigma), con Z ~ N(0, I).  Devuelve VaR y ES.
mc_var_es <- function(R, w, V, alpha, n_sim = 100000, semilla = 123) {
  set.seed(semilla)
  S <- cov(R)
  Z <- matrix(rnorm(n_sim * ncol(R)), n_sim, ncol(R))
  X <- Z %*% chol(S)                       # rendimientos log simulados (media 0)
  L <- -as.numeric((exp(X) - 1) %*% w)
  q <- quantile(L, alpha, type = 7)
  c(VaR = V * as.numeric(q), ES = V * mean(L[L >= q]))
}

# ---- 5. VaR con EWMA (RiskMetrics, lambda = 0.94) sobre el rendimiento del portafolio ----
# Devuelve la desviación estándar pronosticada para cada día t usando datos hasta t-1.
sigma_ewma <- function(rp, lambda = 0.94, n_init = 30) {
  n <- length(rp)
  s2 <- numeric(n)
  s2[1:n_init] <- var(rp[1:n_init])
  for (t in (n_init + 1):n) {
    s2[t] <- lambda * s2[t - 1] + (1 - lambda) * rp[t - 1]^2
  }
  sqrt(s2)
}

# ---- Pruebas de backtesting ----
# x log(y) con la convención 0*log(0) = 0
xlogy <- function(x, y) ifelse(x == 0, 0, x * log(y))

# Prueba de Kupiec (proporción de fallas, POF). H0: tasa de excepciones = p
kupiec <- function(x, N, p) {
  ph <- x / N
  ll0 <- xlogy(N - x, 1 - p) + xlogy(x, p)
  ll1 <- xlogy(N - x, 1 - ph) + xlogy(x, ph)
  LR <- -2 * (ll0 - ll1)
  c(LR = LR, p_valor = 1 - pchisq(LR, df = 1))
}

# Prueba de independencia de Christoffersen. H0: las excepciones no se agrupan
christoffersen_ind <- function(exc) {
  exc <- as.integer(exc)
  a <- exc[-length(exc)]; b <- exc[-1]
  n00 <- sum(a == 0 & b == 0); n01 <- sum(a == 0 & b == 1)
  n10 <- sum(a == 1 & b == 0); n11 <- sum(a == 1 & b == 1)
  pi01 <- n01 / (n00 + n01)
  pi11 <- if ((n10 + n11) > 0) n11 / (n10 + n11) else 0
  pi_  <- (n01 + n11) / (n00 + n01 + n10 + n11)
  ll0 <- xlogy(n00 + n10, 1 - pi_) + xlogy(n01 + n11, pi_)
  ll1 <- xlogy(n00, 1 - pi01) + xlogy(n01, pi01) + xlogy(n10, 1 - pi11) + xlogy(n11, pi11)
  LR <- -2 * (ll0 - ll1)
  c(LR = LR, p_valor = 1 - pchisq(LR, df = 1))
}

# Semáforo de Basilea (99%, 250 días): verde 0-4, amarillo 5-9, rojo >= 10 excepciones
semaforo_basilea <- function(n_exc_250) {
  if (n_exc_250 <= 4) "verde" else if (n_exc_250 <= 9) "amarillo" else "rojo"
}
