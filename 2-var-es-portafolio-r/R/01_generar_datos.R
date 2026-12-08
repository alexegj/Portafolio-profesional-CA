# ======================================================================
# Genera precios diarios SIMULADOS de 4 instrumentos (jul-2021 a jun-2025)
# Características: correlación entre activos, colas gruesas (t de Student, 5 g.l.)
# y volatilidad que se agrupa en el tiempo (regímenes de alta/baja volatilidad).
# Es reproducible: set.seed fijo. Para usar precios REALES, ver README (sección "Datos reales").
# ======================================================================
set.seed(2025)

activos <- c("WALMEX", "CEMEXCPO", "MBONO34", "USDMXN")
mu      <- c(0.10, 0.08, 0.07, 0.02)       # rendimiento anual esperado
sigma   <- c(0.25, 0.45, 0.06, 0.13)       # volatilidad anual
P0      <- c(58, 13.5, 94, 19.4)           # precios iniciales (parecidos a los del Proyecto 1)

#            WALMEX CEMEX MBONO USDMXN
corr <- matrix(c( 1.00,  0.55,  0.15, -0.30,
                  0.55,  1.00,  0.10, -0.35,
                  0.15,  0.10,  1.00, -0.15,
                 -0.30, -0.35, -0.15,  1.00), 4, 4, byrow = TRUE,
               dimnames = list(activos, activos))
stopifnot(all(eigen(corr)$values > 0))      # debe ser definida positiva

# Días hábiles (lunes a viernes) del 1-jul-2021 al 30-jun-2025
f <- seq(as.Date("2021-07-01"), as.Date("2025-06-30"), by = "day")
fechas <- f[!(format(f, "%u") %in% c("6", "7"))]
n <- length(fechas)

# Choques: normal multivariada -> t multivariada (colas gruesas, 5 g.l.)
gl <- 5
Z  <- matrix(rnorm(n * 4), n, 4) %*% chol(corr)
W  <- rchisq(n, df = gl)
Tm <- Z * sqrt(gl / W) * sqrt((gl - 2) / gl)  # varianza 1

# Agrupamiento de volatilidad: multiplicador común AR(1) en logaritmo
h <- numeric(n); for (t in 2:n) h[t] <- 0.98 * h[t - 1] + 0.08 * rnorm(1)
m <- exp(h); m <- m / sqrt(mean(m^2))         # conserva la varianza global

# Rendimientos log diarios y precios
R <- sweep(Tm * m, 2, sigma / sqrt(252), `*`)
R <- sweep(R, 2, (mu - 0.5 * sigma^2) / 252, `+`)
P <- sweep(exp(apply(R, 2, cumsum)), 2, P0, `*`)
P <- rbind(P0, P[-n, ])                        # el primer día es el precio inicial

out <- data.frame(fecha = fechas, round(P, 4))
colnames(out) <- c("fecha", activos)
dir.create("data", showWarnings = FALSE)
write.csv(out, "data/precios_simulados.csv", row.names = FALSE)
cat("Precios simulados:", n, "días x", length(activos), "instrumentos ->", "data/precios_simulados.csv\n")
